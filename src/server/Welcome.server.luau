local Players = game:GetService("Players")

print("[Codebase / Rojo] Welcome script loaded successfully!")

Players.PlayerAdded:Connect(function(player)
	print(string.format("[Codebase / Rojo] Welcome, %s!", player.Name))
end)
