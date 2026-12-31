--!strict
-- StarterPlayer/StarterPlayerScripts/UI/Components/Countdown
-- Render a server timestamp. Only a fresh view can confirm the underlying action.

local Countdown = {}

function Countdown.new(label: TextLabel)
	local timer: thread? = nil
	local function stop()
		if timer then
			task.cancel(timer)
			timer = nil
		end
	end
	local function start(deadline: number, prefix: string, waiting: string)
		stop()
		local function update()
			timer = nil
			local remaining = deadline - workspace:GetServerTimeNow()
			if remaining <= 0 then
				label.Text = waiting
				return
			end
			local seconds = math.ceil(remaining)
			label.Text = if seconds < 60
				then `{prefix}~{seconds}s`
				else string.format(
					"%s~%dm %02ds",
					prefix,
					math.floor(seconds / 60),
					seconds % 60
				)
			-- Align to the next displayed second even after opening midway through one.
			timer = task.delay(remaining - seconds + 1, update)
		end
		update()
	end
	return { Start = start, Stop = stop }
end

return table.freeze(Countdown)
