return function()
	local Signal = require(script.Parent.Signal)

	it("should construct from nothing", function()
		local signal = Signal.new()

		expect(signal).to.be.ok()
	end)

	it("should fire connected callbacks", function()
		local callCount = 0
		local value1 = "Hello World"
		local value2 = 7

		local callback = function(arg1, arg2)
			expect(arg1).to.equal(value1)
			expect(arg2).to.equal(value2)
			callCount = callCount + 1
		end

		local signal = Signal.new()

		local connection = signal:connect(callback)
		signal:fire(value1, value2)

		expect(callCount).to.equal(1)

		connection:disconnect()
		signal:fire(value1, value2)

		expect(callCount).to.equal(1)
	end)

	it("should disconnect handlers", function()
		local callback = function()
			error("Callback was called after disconnect!")
		end

		local signal = Signal.new()

		local connection = signal:connect(callback)
		connection:disconnect()

		signal:fire()
	end)

	it("should fire handlers in order", function()
		local signal = Signal.new()
		local x = 0
		local y = 0

		local callback1 = function()
			expect(x).to.equal(0)
			expect(y).to.equal(0)
			x = x + 1
		end

		local callback2 = function()
			expect(x).to.equal(1)
			expect(y).to.equal(0)
			y = y + 1
		end

		signal:connect(callback1)
		signal:connect(callback2)
		signal:fire()

		expect(x).to.equal(1)
		expect(y).to.equal(1)
	end)

	it("should continue firing despite mid-event disconnection", function()
		local signal = Signal.new()
		local countA = 0
		local countB = 0

		local connectionA
		connectionA = signal:connect(function()
			connectionA:disconnect()
			countA = countA + 1
		end)

		signal:connect(function()
			countB = countB + 1
		end)

		signal:fire()

		expect(countA).to.equal(1)
		expect(countB).to.equal(1)
	end)

	it("should skip listeners that were disconnected during event evaluation", function()
		local signal = Signal.new()
		local countA = 0
		local countB = 0

		local connectionB

		signal:connect(function()
			countA = countA + 1
			connectionB:disconnect()
		end)

		connectionB = signal:connect(function()
			countB = countB + 1
		end)

		signal:fire()

		expect(countA).to.equal(1)
		expect(countB).to.equal(0)
	end)

	it("should throw an error if the argument to `connect` is not a function", function()
		local signal = Signal.new()
		expect(function()
			signal:connect("not a function" :: any)
		end).to.throw()
	end)

	it("should throw an error when disconnecting more than once", function()
		local signal = Signal.new()

		local connection = signal:connect(function() end)
		-- Okay to disconnect once
		expect(connection.disconnect).never.to.throw()

		-- Throw an error if we disconnect twice
		expect(connection.disconnect).to.throw()
	end)

	it("should throw an error when subscribing during dispatch", function()
		local mockStore = {
			_isDispatching = false,
		}
		local signal = Signal.new(mockStore)

		signal:connect(function()
			-- Subscribe while listeners are being fired
			signal:connect(function() end)
		end)

		mockStore._isDispatching = true
		expect(function()
			signal:fire()
		end).to.throw()
	end)

	it("should throw an error when unsubscribing during dispatch", function()
		local mockStore = {
			_isDispatching = false,
		}
		local signal = Signal.new(mockStore)

		local connection
		connection = signal:connect(function()
			connection.disconnect()
		end)

		mockStore._isDispatching = true
		expect(function()
			signal:fire()
		end).to.throw()
	end)

	it("should not fire listeners connected during fire until the next fire", function()
		local signal = Signal.new()
		local lateCount = 0

		signal:connect(function()
			signal:connect(function()
				lateCount = lateCount + 1
			end)
		end)

		signal:fire()
		expect(lateCount).to.equal(0)

		signal:fire()
		expect(lateCount).to.equal(1)
	end)

	it("should handle nested fire with mid-event connect and disconnect", function()
		local signal = Signal.new()
		local events = {}
		local firedNested = false

		local connA
		connA = signal:connect(function()
			table.insert(events, "A")
			if not firedNested then
				firedNested = true
				connA:disconnect()
				signal:connect(function()
					table.insert(events, "C")
				end)
				signal:fire()
			end
		end)

		signal:connect(function()
			table.insert(events, "B")
		end)

		signal:fire()

		expect(#events).to.equal(4)
		expect(events[1]).to.equal("A")
		expect(events[2]).to.equal("B")
		expect(events[3]).to.equal("C")
		expect(events[4]).to.equal("B")
	end)

	it("should compact disconnected listeners and empty _listeners when all disconnect", function()
		local signal = Signal.new()
		local connections = {}
		local callCount = 0

		for i = 1, 80 do
			connections[i] = signal:connect(function()
				callCount = callCount + 1
			end)
		end

		for i = 1, 50 do
			connections[i]:disconnect()
		end

		-- Compaction triggered at 40 dead listeners (50% of 80), leaving 40 entries
		-- with 10 newly dead until the next compaction or fire.
		expect(#signal._listeners).to.equal(40)

		signal:fire()
		expect(callCount).to.equal(30)
		expect(#signal._listeners).to.equal(30)

		for i = 51, 80 do
			connections[i]:disconnect()
		end

		expect(#signal._listeners).to.equal(0)
	end)

	it("should remain usable after a listener throws", function()
		local signal = Signal.new()
		local shouldThrow = true
		local afterCount = 0

		signal:connect(function()
			if shouldThrow then
				error("boom")
			end
		end)

		signal:connect(function()
			afterCount = afterCount + 1
		end)

		expect(function()
			signal:fire()
		end).to.throw()

		shouldThrow = false
		signal:fire()
		expect(afterCount).to.equal(1)
	end)

	it("should release callback references immediately on disconnect before compaction", function()
		local signal = Signal.new()
		local weakRef = setmetatable({}, { __mode = "v" })

		local function connectAndDisconnect()
			local captured = { data = "payload" }
			weakRef.payload = captured
			local conn = signal:connect(function()
				return captured.data
			end)
			-- Keep another live listener so disconnect does not clear the whole list
			signal:connect(function() end)
			conn:disconnect()
		end

		connectAndDisconnect()

		local gc: any = collectgarbage
		if pcall(gc, "collect") then
			pcall(gc, "collect")
			expect(weakRef.payload).to.equal(nil)
		end
	end)

	it("should still compact dead listeners after a listener error during fire", function()
		local signal = Signal.new()
		local c1
		c1 = signal:connect(function()
			c1:disconnect()
			error("listener failure")
		end)
		local secondFired = 0
		signal:connect(function()
			secondFired = secondFired + 1
		end)

		local ok = pcall(function()
			signal:fire()
		end)
		expect(ok).to.equal(false)

		-- Next fire should still work and compact out the disconnected listener
		signal:fire()
		expect(secondFired).to.equal(1)
		expect(#signal._listeners).to.equal(1)
	end)
end
