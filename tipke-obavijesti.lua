-- Otok: SUPER + comma for the island's notifications (Damir, 14.12.2026., stavka 292).
--
-- NOT loaded by anything. Paste this block at the end of ~/.config/hypr/bindings.lua at the same time as
-- `omarchy plugin disable omarchy.notifications`, then `hyprctl reload`. Omarchy's own bindings
-- (/usr/share/omarchy/default/hypr/bindings/utilities.lua) stay untouched: o.rebind unbinds the key and
-- binds it again, the way bindings.lua already changes SUPER + SHIFT + S and SUPER + S.
--
-- Back to Omarchy: delete the block from bindings.lua, `omarchy plugin enable omarchy.notifications`,
-- `hyprctl reload`. Omarchy's lines then bind the keys to its notifications again.
--
-- Each runs `omarchy-shell otok <method>` (Service.qml, ShellIpc "otok").

-- otok-obavijesti: begin
o.rebind("SUPER + comma", "Dismiss, invoke, or focus last notification", { ipc = "otok.noteAct" })
o.rebind("SUPER + SHIFT + comma", "Dismiss all notifications", { ipc = "otok.noteDismissAll" })
o.rebind("SUPER + CTRL + comma", "Control notifications with the keyboard", { ipc = "otok.noteKeyboard" })
o.rebind("SUPER + ALT + comma", "Dismiss last notification", { ipc = "otok.noteDismissOne" })
o.rebind("SUPER + SHIFT + ALT + comma", "Open notification history", { ipc = "otok.noteHistory" })
o.rebind("SUPER + CTRL + ALT + comma", "Toggle silencing notifications", { ipc = "otok.quiet" })
-- otok-obavijesti: end
