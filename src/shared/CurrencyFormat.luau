--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CashMath = require(ReplicatedStorage.Shared.CashMath)

local CurrencyFormat = {}

function CurrencyFormat.Integer(amount: number?): string
	local value = if type(amount) == "number" and amount == amount and amount < math.huge then amount else 0
	local digits = string.format("%.0f", math.max(0, math.floor(value)))
	local grouped = digits:reverse():gsub("(%d%d%d)", "%1,")
	local formatted = grouped:reverse():gsub("^,", "")
	return formatted
end

function CurrencyFormat.Decimal(amount: number?): string
	local cents = CashMath.ToCents(amount) or 0
	return CurrencyFormat.Integer(math.floor(cents / 100)) .. string.format(".%02d", cents % 100)
end

function CurrencyFormat.Cash(amount: number?): string
	return "$" .. CurrencyFormat.Decimal(amount)
end

return table.freeze(CurrencyFormat)
