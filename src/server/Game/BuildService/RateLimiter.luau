--!strict

local RateLimiter = {}

function RateLimiter.create(rate: number, burst: number)
	local buckets = {}
	return {
		Allow = function(key, now: number): boolean
			local bucket = buckets[key] or { Tokens = burst, Time = now }
			buckets[key] = bucket
			bucket.Tokens = math.min(burst, bucket.Tokens + math.max(0, now - bucket.Time) * rate)
			bucket.Time = now
			if bucket.Tokens < 1 then return false end
			bucket.Tokens -= 1
			return true
		end,
		Remove = function(key) buckets[key] = nil end,
	}
end

return RateLimiter
