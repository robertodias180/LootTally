local _, ns = ...

-- The runs of this character that are over, newest first. Only those with loot; the oldest go when there are too many.
local History = {}
ns.History = History

local LIMIT = 100

function History.HasLoot(run)
	return next(run.players) ~= nil
end

function History.Add(run)
	if not History.HasLoot(run) then
		return
	end
	run.recorded, run.inside, run.leftAt, run.over = nil, nil, nil, nil -- only matter while it goes on
	local history = ns.charDB.history
	table.insert(history, 1, run)
	history[LIMIT + 1] = nil
end

--- All runs to choose from, the one going on first.
function History.List(session)
	local list = {}
	if History.HasLoot(session.run) then
		list[1] = session.run
	end
	for _, run in ipairs(session.history) do
		table.insert(list, run)
	end
	return list
end

function History.Remove(session, run)
	for i, other in ipairs(session.history) do
		if other == run then
			table.remove(session.history, i)
			return
		end
	end
end

--- What a run is called, and what else there is to say: a dungeon or raid by its name and then the date, loot from
--- elsewhere by the date and then the place.
function History.Title(run)
	local when = run.startedAt and date("%d %b %Y, %H:%M", run.startedAt) or ""
	if run.instanceID then
		return run.zone, when
	end
	return when, run.zone or ""
end

--- What everyone got in a run, see ns.Standings.
function History.Standings(run)
	local roster = {}
	for name, class in pairs(run.members or {}) do
		table.insert(roster, { name = name, class = class or nil })
	end
	return ns.Standings(run, roster)
end
