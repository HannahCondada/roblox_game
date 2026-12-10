--!strict
-- JATOT - fuel grades and pump states (ReplicatedStorage.Modules.FuelTypes)
-- Shared by the server (ForecourtSystems) and the client (PumpClient).

local FuelTypes = {}

FuelTypes.list = { "Unleaded", "Premium", "Regular" }

export type FuelDef = {
	id: string,
	label: string,
	price: number, -- pesos per litre, shown on the pump
	color: Color3, -- nozzle boot, grade plate, UI button
	textColor: Color3,
}

FuelTypes.def = {
	Unleaded = {
		id = "Unleaded",
		label = "UNLEADED",
		price = 58.40,
		color = Color3.fromRGB(46, 142, 80),
		textColor = Color3.fromRGB(245, 245, 235),
	},
	Premium = {
		id = "Premium",
		label = "PREMIUM",
		price = 64.90,
		color = Color3.fromRGB(190, 46, 38),
		textColor = Color3.fromRGB(245, 245, 235),
	},
	Regular = {
		id = "Regular",
		label = "REGULAR",
		price = 55.20,
		color = Color3.fromRGB(196, 198, 200),
		textColor = Color3.fromRGB(24, 24, 26),
	},
} :: { [string]: FuelDef }

function FuelTypes.isValid(id: any): boolean
	return type(id) == "string" and FuelTypes.def[id] ~= nil
end

function FuelTypes.get(id: string?): FuelDef?
	return id and FuelTypes.def[id] or nil
end

-- Label for any request, including ones that are not a real grade (future horror customers).
function FuelTypes.label(id: string?): string
	local d = id and FuelTypes.def[id]
	return d and d.label or string.upper(tostring(id or "?"))
end

-- Pump states (attribute "PumpState" on every pump model). Managed only by the server.
FuelTypes.State = {
	Available = "Available",
	Approaching = "CustomerApproaching",
	Occupied = "Occupied",
	Awaiting = "AwaitingPumper",
	Fueling = "Fueling",
	Completed = "ServiceCompleted",
	Releasing = "Releasing",
}

FuelTypes.StateLabel = {
	Available = "BAKANTE · AVAILABLE",
	CustomerApproaching = "PARATING · INCOMING",
	Occupied = "MAY CUSTOMER · OCCUPIED",
	AwaitingPumper = "NAGHIHINTAY · WAITING",
	Fueling = "NAGKAKARGA · FUELING",
	ServiceCompleted = "TAPOS · DONE",
	Releasing = "RESET",
}

FuelTypes.StateColor = {
	Available = Color3.fromRGB(70, 200, 110),
	CustomerApproaching = Color3.fromRGB(230, 190, 70),
	Occupied = Color3.fromRGB(230, 150, 60),
	AwaitingPumper = Color3.fromRGB(240, 120, 50),
	Fueling = Color3.fromRGB(70, 160, 240),
	ServiceCompleted = Color3.fromRGB(120, 220, 160),
	Releasing = Color3.fromRGB(120, 120, 120),
}

FuelTypes.REMOTE = "Fuel" -- ReplicatedStorage.RemoteEvents.Fuel
FuelTypes.PUMPER_ROLE = "Pumper"

return FuelTypes
