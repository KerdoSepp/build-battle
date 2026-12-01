--!strict
-- Cash is saved in dollars; arithmetic uses integer cents to avoid accumulating drift.
local MAX_CENTS = 2 ^ 50 -- Keeps dollar/cent round trips precise within this range.
local MAX_AMOUNT = MAX_CENTS / 100

local CashMath = { MaxCents = MAX_CENTS, MaxAmount = MAX_AMOUNT }

function CashMath.ToCents(amount: any): number?
	if type(amount) ~= "number" or amount ~= amount or amount < 0 or amount > MAX_AMOUNT then return nil end
	local cents = math.floor(amount * 100 + 0.5 + 1e-7)
	return if cents <= MAX_CENTS then cents else nil
end

function CashMath.FromCents(cents: number): number
	return cents / 100
end

function CashMath.Round(amount: any): number?
	local cents = CashMath.ToCents(amount)
	return if cents then CashMath.FromCents(cents) else nil
end

return table.freeze(CashMath)
