return function()
	local NoYield = require(script.Parent.NoYield)

	it("should call functions normally", function()
		local callCount = 0

		local function test(a, b)
			expect(a).to.equal(5)
			expect(b).to.equal(6)

			callCount = callCount + 1

			return 11, "hello"
		end

		local a, b = NoYield(test, 5, 6)

		expect(a).to.equal(11)
		expect(b).to.equal("hello")
	end)

	it("should throw on yield", function()
		local preCount = 0
		local postCount = 0

		local function testMethod()
			preCount = preCount + 1
			wait()
			postCount = postCount + 1
		end

		local ok, err = pcall(NoYield, testMethod)

		expect(preCount).to.equal(1)
		expect(postCount).to.equal(0)

		expect(ok).to.equal(false)
		expect(err:find("Attempted to yield inside changed event!")).to.be.ok()
		expect(err:find("NoYield.spec")).to.be.ok()
	end)

	it("should propagate error messages", function()
		local count = 0

		local function test()
			count = count + 1
			error("foo")
		end

		local ok, err = pcall(NoYield, test)

		expect(ok).to.equal(false)
		expect(err:find("foo")).to.be.ok()
		expect(err:find("NoYield.spec")).to.be.ok()
	end)

	it("should handle non-string error messages", function()
		local count = 0

		local function makeErrorObject()
			return setmetatable({
				message = "errored with an error object",
				stack = debug.traceback(),
			}, {
				__tostring = function(self)
					return self.message .. "\n" .. self.stack
				end,
			})
		end

		local function test()
			count = count + 1
			error(makeErrorObject())
		end

		local ok, err = pcall(NoYield, test)

		expect(ok).to.equal(false)
		expect(err:find("errored with an error object")).to.be.ok()
		expect(err:find("NoYield.spec")).to.be.ok()
	end)

	it("should support re-entrant calls and 3+ arguments", function()
		local function inner(a, b, c)
			return a + b + c, "inner"
		end

		local function outer(x, y, z)
			local sum, tag = NoYield(inner, x, y, z)
			return sum * 2, tag
		end

		local doubled, tag = NoYield(outer, 1, 2, 3)
		expect(doubled).to.equal(12)
		expect(tag).to.equal("inner")
	end)

	it("should recover cleanly after yielding or erroring across pooled calls", function()
		local okYield = pcall(NoYield, function()
			wait()
		end)
		expect(okYield).to.equal(false)

		local okErr = pcall(NoYield, function()
			error("boom")
		end)
		expect(okErr).to.equal(false)

		local a, b = NoYield(function(x)
			return x + 1, "ok"
		end, 41)
		expect(a).to.equal(42)
		expect(b).to.equal("ok")
	end)
end
