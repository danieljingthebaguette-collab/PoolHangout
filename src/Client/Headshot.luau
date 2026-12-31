--!strict
-- Players' headshots by user id, each asked for once. Asking Roblox can wait or fail, so what shows one draws a figure
-- (Ui.silhouette) until it comes.

local Players = game:GetService("Players")

local Headshot = {}

local images: { [number]: string } = {}

-- Calls `use` with the picture: at once if it's known, later if Roblox answers, never if it can't
function Headshot.get(userId: number, use: (image: string) -> ())
	local known = images[userId]
	if known then
		use(known)
		return
	end
	task.spawn(function()
		local ok, image = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			userId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size150x150
		)
		if ok then
			images[userId] = image
			use(image)
		end
	end)
end

return Headshot
