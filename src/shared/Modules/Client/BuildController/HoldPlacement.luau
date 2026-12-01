-- A stroke owns its original surface and visited cells, not a delayed callback.
local HoldPlacement = {}

function HoldPlacement.new(delay, interval)
	local stroke
	return {
		Get = function() return stroke end,
		Stop = function() stroke = nil end,
		Begin = function(input, sessionId, character, surface, key, style, now, button)
			stroke = {
				Input = input, SessionId = sessionId, Character = character, Button = button,
				Plane = { Position = surface.Position, Normal = surface.Normal, Source = surface.Source, Keys = { [key] = true } },
				Style = { Tool = style.Tool, Material = style.Material, Transparency = style.Transparency, Color = style.Color },
				NextAt = now + delay,
			}
			return stroke
		end,
		Ready = function(now) return stroke ~= nil and now >= stroke.NextAt end,
		Mark = function(key, now)
			if not stroke or stroke.Plane.Keys[key] then return false end
			stroke.Plane.Keys[key] = true
			stroke.NextAt = now + interval
			return true
		end,
		MatchesStyle = function(style)
			if not stroke then return false end
			local original = stroke.Style
			return style.Tool == original.Tool and style.Material == original.Material
				and style.Transparency == original.Transparency and style.Color == original.Color
		end,
	}
end

return HoldPlacement
