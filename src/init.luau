-------------------//MODULES//--------------------

local Charm = require(script.Parent.Charm)
local Vide = require(script.Parent.Vide)

------------------//VARIABLES//-------------------

local class = {}

------------------//FUNCTIONS//-------------------

---------------------//MAIN//---------------------

export type Atom<T> = (state: (((T) -> T) | T)?) -> T
export type Cleanup = () -> ()

--[=[
	Subscribes to the state of an atom and returns a Vide source.
	
	@param callback The atom or selector to subscribe to.
	@return The reactive source.
]=]
local function useAtom<State>(callback: () -> State): State
	local state = Vide.source(callback())
	local unsubscribe = Charm.subscribe(callback, function(value)
		task.spawn(state, value)
	end)
	Vide.cleanup(unsubscribe)
	return state
end
class.useAtom = useAtom

type DeriveValueBase<ValueObj, ValueType> =
	((valueBase: ValueObj, transform: nil) -> (Cleanup, Atom<ValueType>))
	& (<T>(valueBase: ValueObj, transform: (val: any) -> T) -> (Cleanup, Atom<T>))

type UseValueBase =
	& DeriveValueBase<BoolValue, boolean>
	& DeriveValueBase<CFrameValue, CFrame>
	& DeriveValueBase<Color3Value, Color3>
	& DeriveValueBase<NumberValue, number>
	& DeriveValueBase<ObjectValue, Instance>
	& DeriveValueBase<StringValue, string>
	& DeriveValueBase<Instance, any>
--[=[
	Creates an atom that reflects the Value property of a ValueBase instance (like NumberValue, StringValue, etc.).
	Automatically updates the atom when the Value property changes.
	
	@param valueBase The ValueBase instance to track.
	@return The reactive atom that reflects the ValueBase's Value.
]=]
local function useValueBase<T>(valueBase: StringValue | NumberValue | BoolValue, transform: ((val: any) -> T)?): (Cleanup, Atom<T>)
	local function map(val)
		if transform then
			return transform(val)
		else
			return val
		end
	end

	local atom = Charm.atom(map(valueBase.Value))
	local conn = valueBase:GetPropertyChangedSignal('Value'):Connect(function()
		atom(map(valueBase.Value))
	end)
	return function()
		conn:Disconnect()
		conn = nil
	end, atom
end
class.useValueBase = (useValueBase :: any) :: UseValueBase

local function apply(instance: Instance)
	return function(props)
		local cleanups = {}

		for key, val in props do
			if typeof(key) == 'string' then
				if Charm.isAtom(val) then
					instance[key] = Charm.peek(val)

					local cleanup = Charm.subscribe(val, function(new)
						instance[key] = new
					end)

					table.insert(cleanups, cleanup)
				else
					instance[key] = val
				end
			elseif typeof(key) == 'number' and typeof(val) == 'function' then
				local old = nil
				local cleanup = Charm.effect(function()
					local val = val()
					if typeof(val) == 'Instance' then
						if old then old.Parent = nil end
						old = val
						val.Parent = instance
					elseif typeof(val) == 'nil' and old then
						old = nil
						old.Parent = nil
					end
				end)
				table.insert(cleanups, cleanup)
			end
		end

		-- cleanup
		return function()
			for _, cleanup in cleanups do
				cleanup()
			end
			table.clear(cleanups)
		end
	end
end
class.apply = apply

return class
