--!strict

return table.freeze({
	MinPlayers = 2,
	LobbyDuration = 15,
	BuildDuration = 180,
	VoteDuration = 12,
	ResultsDuration = 10,
	BlockSize = 3,
	MaxLayers = 24,
	MaxBlocks = 600,
	PlotSpacing = 160,
	PlotOrigin = Vector3.new(0, 0.5, 500),
	MaxEditDistance = 180,
	RequestRate = 10,
	RequestBurst = 16,
	AutoPlaceDelay = 0.5,
	AutoPlaceInterval = 0.16,
	Materials = table.freeze({
		"SmoothPlastic", "Plastic", "Wood", "WoodPlanks", "Metal", "DiamondPlate",
		"Concrete", "Brick", "Cobblestone", "Slate", "Marble", "Granite",
		"Glass", "Neon", "Grass", "Sand", "Ice", "Fabric",
	}),
})
