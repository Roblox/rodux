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
			signal:connect("not a function")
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
			_isDispatching = false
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
			_isDispatching = false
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

	it("should not fire listeners connected during fire", function()
		local signal = Signal.new()
		local countA = 0
		local countB = 0

		signal:connect(function()
			countA = countA + 1
			signal:connect(function()
				countB = countB + 1
			end)
		end)

		signal:fire()
		expect(countA).to.equal(1)
		expect(countB).to.equal(0)

		signal:fire()
		expect(countA).to.equal(2)
		expect(countB).to.equal(1)
	end)

	it("should preserve order and compact listeners across many disconnects", function()
		local signal = Signal.new()
		local connections = {}
		local fired = {}

		for i = 1, 80 do
			connections[i] = signal:connect(function()
				table.insert(fired, i)
			end)
		end

		for i = 1, 80 do
			if i % 2 == 0 then
				connections[i]:disconnect()
			end
		end

		signal:fire()
		expect(#fired).to.equal(40)
		for idx = 1, 40 do
			expect(fired[idx]).to.equal(idx * 2 - 1)
		end
		expect(#signal._listeners).to.equal(40)

		for i = 1, 80 do
			if i % 2 == 1 then
				connections[i]:disconnect()
			end
		end

		expect(#signal._listeners).to.equal(0)
	end)

	it("should handle mid-fire compaction without skipping or double-firing listeners", function()
		local signal = Signal.new()
		local connections = {}
		local fired = {}

		-- Disconnect enough listeners during the first callback to trigger compaction mid-fire
		connections[1] = signal:connect(function()
			table.insert(fired, 1)
			for i = 2, 41 do
				connections[i]:disconnect()
			end
		end)

		for i = 2, 60 do
			connections[i] = signal:connect(function()
				table.insert(fired, i)
			end)
		end

		signal:fire()

		expect(#fired).to.equal(20)
		expect(fired[1]).to.equal(1)
		for idx = 2, 20 do
			expect(fired[idx]).to.equal(idx + 40)
		end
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

		if pcall(collectgarbage, "collect") then
			collectgarbage("collect")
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