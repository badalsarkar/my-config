--- Mirror yazi's yank onto the Wayland system clipboard, so files copied or cut here can
--- be pasted into GUI apps (Thunar, file dialogs) and not just back into yazi.
---
--- The payload is `x-special/gnome-copied-files`: a verb line (`copy` or `cut`) followed by
--- one `file://` URI per line. That format is the only one carrying the cut-vs-copy verb --
--- a bare `text/uri-list` always pastes as a copy -- and wl-copy serves a single MIME type
--- per invocation, so it is the one worth offering.
---
--- yazi 26's own clipboard plugin does this over an extended terminal protocol
--- (`ReadClipboard`, `AgreeDrag`), which Alacritty does not implement; hence wl-copy.

local M = {}

-- Same rule the built-in dnd plugin uses: the selection if there is one, else the hovered file.
local selected_uris = ya.sync(function()
	local uris = {}
	for _, f in pairs(cx.active.selected) do
		uris[#uris + 1] = "file://" .. ya.percent_encode(tostring(f.path))
	end
	if #uris == 0 and cx.active.current.hovered then
		uris[1] = "file://" .. ya.percent_encode(tostring(cx.active.current.hovered.path))
	end
	return uris
end)

function M:entry(job)
	local cut = job.args[1] == "cut"

	-- Read the selection before yanking, not after: `yank` clears it, and chaining the two
	-- from the keymap loses the race -- the plugin's sync block runs once the selection is
	-- already gone, leaving only the hovered file. So the yank is emitted from in here.
	local uris = selected_uris()
	ya.emit("yank", cut and { cut = true } or {})

	if #uris == 0 then
		return
	end

	local child, err = Command("wl-copy")
		:arg({ "--type", "x-special/gnome-copied-files" })
		:stdin(Command.PIPED)
		:stdout(Command.NULL)
		:stderr(Command.NULL)
		:spawn()
	if not child then
		return ya.notify {
			title = "System clipboard",
			content = string.format("Failed to start `wl-copy`: %s", err),
			level = "error",
			timeout = 5,
		}
	end

	-- No trailing newline -- readers take one as an empty final entry.
	child:write_all((cut and "cut\n" or "copy\n") .. table.concat(uris, "\n"))
	child:flush()
	-- wl-copy reads until EOF, so stdin has to be closed rather than just flushed.
	ya.drop(child:take_stdin())
	-- It then forks a server to answer paste requests; this parent exits immediately.
	child:wait_with_output()
end

return M
