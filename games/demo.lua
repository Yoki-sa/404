-- The window with the design's own pages, to look at: loadstring(...)("demo"). Its controls do nothing.
local UI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Yoki-sa/404/main/ui.lua"))()

UI.new({ tagId = "demo", tabs = {
	{ name = "Display", toggles = { { "Fullscreen", true }, { "V-Sync", true }, { "HDR", false } }, fields = { { "Profile name", "Living room", "Name this setup" } },
		sliders = { { "Brightness", 0, 100, 70, "%" }, { "Contrast", 0, 100, 50, "%" }, { "Field of view", 60, 120, 90, "°" } },
		picks = { { "Resolution", { "2160p", "1440p", "1080p", "720p" }, 2 }, { "Quality", { "Low", "Medium", "High", "Ultra" }, 3 } }, act = { "Apply changes", "Applying", "Applied" } },
	{ name = "Sound", toggles = { { "Mute all", false }, { "Spatial audio", true }, { "Subtitles", true } }, fields = { { "Device name", "Studio cans", "Name this device" } },
		sliders = { { "Master", 0, 100, 80, "%" }, { "Music", 0, 100, 55, "%" }, { "Effects", 0, 100, 75, "%" } },
		picks = { { "Output", { "System", "Headphones", "TV", "USB" }, 2 }, { "Voice", { "English", "Français", "Deutsch" }, 1 } }, act = { "Test sound", "Playing", "Played" } },
	{ name = "Controls", toggles = { { "Invert Y axis", false }, { "Vibration", true }, { "Aim assist", true } }, fields = { { "Profile name", "Default", "Name this profile" } },
		sliders = { { "Sensitivity", 1, 100, 42, "" }, { "Deadzone", 0, 50, 8, "%" }, { "Scroll speed", 1, 10, 4, "×" } },
		picks = { { "Device", { "Mouse", "Controller", "Touch" }, 1 }, { "Crouch", { "Hold", "Toggle" }, 1 } }, act = { "Save profile", "Saving", "Saved" } },
	{ name = "Network", toggles = { { "Show ping", true }, { "Join last server", true }, { "Low bandwidth", false } }, fields = { { "Server address", "play.example.net:7777", "host:port" } },
		sliders = { { "Max upload", 1, 100, 25, " Mb/s" }, { "Packet buffer", 0, 200, 60, " ms" }, { "Retry after", 1, 30, 5, " s" } },
		picks = { { "Region", { "Auto", "Europe", "America", "Asia" }, 1 }, { "Protocol", { "UDP", "TCP" }, 1 } }, act = { "Test connection", "Testing", "24 ms" } },
	{ name = "Account", toggles = { { "Show when online", true }, { "Friend requests", false }, { "Cloud sync", true } }, fields = { { "Display name", "nobody", "Your name" } },
		sliders = { { "Notification volume", 0, 100, 40, "%" }, { "Away after", 1, 60, 10, " min" }, { "Keep history", 1, 90, 30, " days" } },
		picks = { { "Profile", { "Public", "Friends", "Private" }, 2 }, { "Time zone", { "UTC", "London", "New York", "Tokyo" }, 1 } }, act = { "Save account", "Saving", "Saved" } },
} })
