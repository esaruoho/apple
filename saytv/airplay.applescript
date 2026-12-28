-- airplay.applescript — send this Mac's screen to an Apple TV (Screen Mirroring), by script.
--   osascript airplay.applescript list            names of the Apple TVs on offer
--   osascript airplay.applescript on [name]       connect (first one, or the one whose name contains [name])
--   osascript airplay.applescript off             disconnect
--   osascript airplay.applescript dump            every control in the Screen Mirroring panel (for debugging)
-- Apple gives no command or API to start AirPlay screen mirroring, so this presses the same
-- controls a person would, in Control Centre. It finds them by identifier, not by label,
-- so it works in any language. It clicks; it never types, so it cannot land in another app.
-- Used by bin/saytv. FEATURE-CARD >> features/saytv.feature

on run argv
	set verb to "list"
	-- (the variable is not called "action": inside System Events that word is a class, and every comparison fails)
	set wanted to ""
	if (count of argv) > 0 then set verb to item 1 of argv
	if (count of argv) > 1 then set wanted to item 2 of argv
	tell application "System Events" to tell process "ControlCenter"
		set cc to (first menu bar item of menu bar 1 whose value of attribute "AXIdentifier" is "com.apple.menuextra.controlcenter")
		-- Open Control Centre and find its Screen Mirroring button. The panel can take a couple
		-- of seconds to appear, and one that is still closing from a moment ago counts as a
		-- window and then vanishes, so: look, and if it is not there, open it and look again.
		set out to ""
		set mirrorButton to missing value
		try
			repeat 4 times
				if (count of windows) is 0 then click cc
				repeat 20 times
					if (count of windows) > 0 then exit repeat
					delay 0.25
				end repeat
				delay 0.7
				try
					set found to my walk(window 1, "controlcenter-screen-mirroring", 3)
					if (count of found) > 0 then
						set mirrorButton to item 1 of found
						exit repeat
					end if
				end try
				delay 0.8
			end repeat
			if mirrorButton is missing value then error "Screen Mirroring is not in Control Centre"
			perform action 1 of mirrorButton
			-- the list of Apple TVs fills in over a few seconds
			set devices to {}
			repeat 16 times
				delay 0.5
				set devices to {}
				repeat with d in my walk(window 1, "screen-mirroring-device-AirPlay", 4)
					try
						-- the device's own control has value 0 (free) or 1 (connected): a checkbox when
						-- free, a disclosure control when connected; its labels and buttons have neither
						set v to (value of d) as text
						if v is "0" or v is "1" then set end of devices to contents of d
					end try
				end repeat
				if (count of devices) > 0 then exit repeat
			end repeat
			if verb is "dump" then
				repeat with e in my walk(window 1, "", 4)
					try
						set out to out & (class of e as text) & " | " & (value of attribute "AXIdentifier" of e as text) & " | " & (value of e as text) & " | " & (description of e as text) & " | " & (title of e as text) & linefeed
					end try
				end repeat
			else if (count of devices) is 0 then
				set out to "NONE"
			else if verb is "list" then
				repeat with d in devices
					set out to out & my deviceName(d) & tab & (value of d as text) & linefeed
				end repeat
			else
				set target to missing value
				repeat with d in devices
					if verb is "off" then
						if (value of d as text) is "1" then set target to contents of d
					else if wanted is "" or my deviceName(d) contains wanted then
						if target is missing value then set target to contents of d
					end if
				end repeat
				if target is missing value then
					if verb is "off" then
						set out to "ALREADY OFF"
					else
						set out to "NO MATCH"
					end if
				else if verb is "on" and (value of target as text) is "1" then
					set out to "ALREADY ON" & tab & my deviceName(target)
				else
					set n to my deviceName(target)
					click target
					set out to "OK" & tab & n
				end if
			end if
		on error msg
			set out to "ERROR" & tab & msg
		end try
		delay 0.5
		try
			-- close Control Centre again if it is still open
			if (count of windows) > 0 then click cc
			repeat 12 times
				if (count of windows) is 0 then exit repeat
				delay 0.25
			end repeat
		end try
		return out
	end tell
end run

on deviceName(d)
	tell application "System Events"
		try
			set t to (title of d as text)
			if t is not "" and t is not "missing value" then return t
		end try
		try
			set t to (value of attribute "AXAttributedDescription" of d as text)
			if t is not "" and t is not "missing value" then return t
		end try
		try
			set t to (name of d as text)
			if t is not "" and t is not "missing value" then return t
		end try
		try
			repeat with c in (UI elements of d)
				try
					set t to (value of c as text)
					if t is not "" and t is not "missing value" then return t
				end try
			end repeat
		end try
		return (value of attribute "AXIdentifier" of d as text)
	end tell
end deviceName

-- Every element under `root` (to `depth` levels) whose identifier starts with `prefix`.
-- ("entire contents" returns nothing on the Control Centre panel, so walk it by hand.)
on walk(root, prefix, depth)
	set hits to {}
	tell application "System Events"
		try
			repeat with e in (UI elements of root)
				set el to contents of e
				try
					set ident to (value of attribute "AXIdentifier" of el) as text
					if prefix is "" or ident starts with prefix then set end of hits to el
				end try
				if depth > 1 then set hits to hits & my walk(el, prefix, depth - 1)
			end repeat
		end try
	end tell
	return hits
end walk
