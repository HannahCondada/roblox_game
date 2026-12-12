-- GroupRegistry unit test. Run in the lobby place's command bar (edit mode):
--   require(game.ServerScriptService.LobbySystems.GroupRegistry) is used directly; nothing is changed.
-- Paste this file into the command bar, or run it with execute_luau.
local R = require(game:GetService("ServerScriptService").LobbySystems.GroupRegistry)
local results, fails = {}, 0
local function check(name, cond) if not cond then fails += 1; table.insert(results, "FAIL " .. name) else table.insert(results, "ok   " .. name) end end
local A,B,Cp,D,E,F = {n="A"},{n="B"},{n="C"},{n="D"},{n="E"},{n="F"}
local r = R.new(4, 2)
local g1 = r:create(A, nil).group
check("create takes slot 1", g1.slot == 1 and g1.leader == A)
check("no double membership (create)", r:create(A).err == "alreadyInGroup")
check("join ok", r:join(B, g1.id).ok)
check("no double membership (join)", r:join(B, g1.id).err == "alreadyInGroup")
r:join(Cp, g1.id); r:join(D, g1.id)
check("4/4", #g1.members == 4)
check("full group refused", r:join(E, g1.id).err == "groupFull")
local g2 = r:create(E, nil).group
check("second group slot 2", g2.slot == 2)
check("no free terminal", r:create(F, nil).err == "noTerminal")
check("taken slot refused", r:create(F, 1).err == "noTerminal")
check("bad slot refused", r:create(F, 9).err == "noTerminal" and r:create(F, 1.5).err == "noTerminal")
check("non-leader cannot start", r:canStart(B).err == "notLeader")
check("leader can start", r:canStart(A).ok)
-- leader disconnect -> transfer to longest member
local res = r:remove(A)
check("leader transfer", res.newLeader == B and g1.leader == B and res.wasLeader)
check("members 3/4", #g1.members == 3)
-- leave refused while teleporting, remove still works
r:setStatus(g1, "teleporting")
check("leave locked while teleporting", r:leave(Cp).err == "groupBusy")
check("join refused while busy", r:join(F, g1.id).err == "groupBusy")
check("disconnect still removes", r:remove(Cp).ok)
r:setStatus(g1, "open")
check("leave ok", r:leave(D).ok)
local last = r:leave(B)
check("empty group removed", last.disbanded and r:get(g1.id) == nil and r:atSlot(1) == nil)
check("slot reusable", r:create(F, 1).ok)
check("join missing group", r:join(A, 999).err == "groupGone")
check("not in group", r:leave(A).err == "notInGroup")
-- countdown leader leave reported
local g3 = r:groupOf(F)
r:join(A, g3.id)
r:setStatus(g3, "countdown")
local rr = r:leave(F)
check("countdown leader leave flagged", rr.wasLeader and rr.statusBefore == "countdown" and rr.newLeader == A)
-- snapshot
local snap = r:snapshot(function(p) return { name = p.n, display = p.n, userId = 0 } end)
check("snapshot lists groups by slot", #snap.groups == 2 and snap.groups[1].slot == 1 and snap.groups[2].slot == 2)
check("snapshot leader flag", snap.groups[1].members[1].leader == true)
-- many simultaneous groups
local big = R.new(4, 8)
local players = {}
for i = 1, 32 do players[i] = { n = "p" .. i } end
for gi = 0, 7 do
  local g = big:create(players[gi * 4 + 1]).group
  for k = 2, 4 do big:join(players[gi * 4 + k], g.id) end
end
local okAll = true
for gi = 1, 8 do local g = big:atSlot(gi); if not g or #g.members ~= 4 then okAll = false end end
check("8 full groups at once", okAll)
for i = 1, 32 do if big:groupOf(players[i]) == nil then okAll = false end end
check("every player in exactly one group", okAll)
return string.format("%d checks, %d failed\n", #results, fails) .. table.concat(results, "\n")
