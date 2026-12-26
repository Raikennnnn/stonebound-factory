-- Legacy compatibility service.
-- Physical production/refining/selling is owned by MaterialService.
local MachineService = {}

function MachineService.Init(_dataService, _broadcastFunction, _lotService)
	-- Intentionally no passive currency loop.
end

function MachineService.Tick(_player)
	-- Intentionally no-op. Credits are only awarded by the Sell Booth.
end

return MachineService