-- Chop Shop - Job (Official Release) | Stable V1.0.3 | CHOP UP STOLEN VEHICLE native Triangle interaction.
-- Source/reference acknowledgements: VIModLoader (flashierpeak), VISE (letilav0),
-- Kerosene (ACDevkit), ViceHook (0x000NULL), Homestead (seven), and Palmshift
-- (Piixell), with thanks to all upstream contributors. See CREDITS.md for the
-- file-level reference list and distinction between dependencies and research.
-- No custom loader required. Original wallet/BuckMe and fade logic retained.
-- Test on a backup save. Avoid creation of the garage record by selling outside.
-- No inventory mutation, teleportation, raw memory writes, or repeated deletion.
-- GTA VI documented native ABI: https://github.com/letilav0/VISE/blob/main/docs/re-deep/vehicle-physics-controls-1.0.2.1.md
-- Waypoint ABI: https://github.com/letilav0/VISE/blob/main/scripts/lib/world_nav.luau
-- Hold LEFT D-pad for 1 second on foot to start inside an owned garage, or cancel.

local WALLET = 0x96F2DE61
local WALLET_CAP = 20000 -- documented GTA VI pocket-cash cap
local HOLD_SECONDS = 1.0
local STARTUP_MESSAGE = "Head to one of your garages."
local STARTUP_LINE2 = "We have business to attend to."
local LOAD_MESSAGE = "Chop Shop - Job (Official Release)"
local SCRIPT_VERSION = "V1.0.3 STABLE"
local startup_ready = false
local startup_valid_time = 0
local startup_cam_time = 0
local hold_time = 0
local hold_latched = true -- Require a release after loading or an invalid context.
local payment_native_errors = {}
local MIN_AWAY = 200
local PAY_MIN, PAY_MAX = 1500, 2500 -- fallback for unclassified/unsupported vehicles
local DISTANCE_BONUS_PER_KM = 500 -- additional payout beyond the 200 m minimum
local MAX_DISTANCE_BONUS = 2500
local AUTO_WAYPOINT = true
-- Damage affects the vehicle's base value; the earned distance bonus is protected.
-- GTA VI health reads are normalized 0..1, not GTA V's 0..1000 scale.
local BODY_DAMAGE_WEIGHT = 0.60
local MAX_DAMAGE_LOSS = 0.80 -- at least 20% of base value is paid
local GET_VEHICLE_BODY_HEALTH = "0x81CC3E91BDEEC47A"
local GET_VEHICLE_ENGINE_HEALTH = "0xBC4DDF7E6F240053"
local VEHICLE_FADE_SECONDS = 3.0 -- editable duration; fade only after full payment
local FADE_UPDATE_INTERVAL = 0.10
local DELETE_VERIFY_SECONDS = 0.25
-- VEHICLE::DELETE_VEHICLE, pointer to a 16-byte vehicle script GUID.
-- GTA VI PS5 01.002.001 / 01.003.001 loader native tables list this hash.
-- Unlike generic entity removal, use the vehicle-specific destruction path.
local DELETE_VEHICLE = "0x73B58F071DF56F62"

local IS_VEHICLE_SEAT_FREE = "0x355B131B1FAD3E4E"
local GET_VEHICLE_NUMBER_OF_PASSENGERS = "0x8832864DA60C0E9A"
-- Independent millisecond clocks; never treat the callback's dt as milliseconds.
local GET_SYSTEM_TIME = "0xE81CA5834180DDAB"
local GET_GAME_TIMER = "0x582C0998B0981713"
local IS_MISSION_ENTITY = "0xB24B442EEC7E6F09"
local GET_ENTITY_ALPHA = "0xB050D415E44AFE9D"
local SET_ENTITY_ALPHA = "0xE2618458F20896D4"

-- Gameplay balance settings, not retail vehicle prices.
-- GTA VI eVehicleClass (0..29); known road-vehicle classes have fixed base payouts.
local VEHICLE_PRICES = {
    [0] = { "Compact", 1500 },
    [1] = { "Sedan", 1800 },
    [2] = { "SUV", 2200 },
    [3] = { "Coupe", 2000 },
    [4] = { "Muscle car", 2700 },
    [5] = { "Sports classic", 3000 },
    [6] = { "Sports car", 3500 },
    [7] = { "Supercar", 5000 },
    [8] = { "Motorcycle", 1500 },
    [9] = { "Off-road", 2300 },
    [12] = { "Van", 1700 },
    [29] = { "Pickup", 2200 },
}

local GET_VEHICLE_CLASS = "0xB9A1D69F41F0839E"
local SET_WAYPOINT = "0x43D5F41AED047FF0"
local WAYPOINT_ACTIVE = "0x3954A11BDFD4E440"
local GET_WAYPOINT_COORDS = "0x3C0878C4D64CF2F8"
local CLEAR_WAYPOINT = "0xFDF2CBC60573BE17"
local optional_errors = {}

-- Base-game garages. Entrance and room positions recorded in game.
-- Property IDs are carried over from the earlier Homestead-derived list.
local GARAGES = {
    { name = "Mitchell Auto Center", property = 0x3CE76600, entrance = { -5451.8, 3594.5, 68.0 }, room = { -5442.7, 3592.5, 68.0 }, mechanic = { -5456.0, 3592.4, 68.0 } },
    { name = "7th Avenue Garage", property = 0xD11302F8, entrance = { -1406.2, -702.5, 3.2 }, room = { -1407.7, -693.2, 3.2 }, mechanic = { -1410.8, -700.5, 3.2 } },
    { name = "Vela Rota Drive Garage", property = 0x4035403B, entrance = { -6833.5, 17.0, 9.2 }, room = { -6840.6, 16.2, 9.1 }, mechanic = { -6833.2, 14.5, 9.2 } },
    { name = "Persistence Road Garage", property = 0x846AE545, entrance = { -1708.5, 2629.6, 13.8 }, room = { -1710.0, 2639.0, 13.8 }, mechanic = { -1704.9, 2632.3, 13.8 } },
    { name = "Wyatt Motors", property = 0x7223969A, entrance = { -2678.3, 4034.1, 24.3 }, room = { -2684.7, 4030.9, 24.5 }, mechanic = { -2676.4, 4031.8, 24.4 } },
    { name = "Bonita Court Garage", property = 0x1D2920C4, entrance = { 1512.5, 2050.3, 5.6 }, room = { 1508.1, 2057.0, 5.6 }, mechanic = { 1509.0, 2047.8, 5.6 } },
    { name = "Atlantic Court Garage", property = 0x25797657, entrance = { 1828.6, 1020.8, 3.8 }, room = { 1820.0, 1020.6, 3.9 }, mechanic = { 1827.7, 1025.1, 3.8 } },
    { name = "Store n' Bolt", property = 0x4B6DC92F, entrance = { -2916.7, 4217.3, 23.7 }, room = { -2926.3, 4212.6, 23.7 }, mechanic = { -2916.5, 4214.0, 23.7 } },
    -- Recorder pairs from the user's latest log. Names/property hashes matched
    -- against the existing garage-only catalogue; ownership is still queried live.
    { name = "Cutwater Garage", property = 0x03A8C82A, entrance = { -978.5, 1385.4, 4.5 }, room = { -978.4, 1378.1, 4.5 }, mechanic = { -975.843, 1391.569, 3.357 } },
    { name = "Underpass Garage", property = 0xA5E222D4, entrance = { -668.4, 1388.0, 3.1 }, room = { -672.9, 1381.4, 3.1 }, mechanic = { -664.795, 1392.854, 1.996 } },
    { name = "Pallet Row Garage", property = 0xBA1CA319, entrance = { -1818.1, 442.6, 3.4 }, room = { -1824.4, 441.3, 3.5 }, mechanic = { -1814.456, 448.370, 2.165 } },
    { name = "Canal Yard Garage", property = 0x242F09FB, entrance = { -1361.7, -376.9, 3.6 }, room = { -1368.7, -379.7, 3.7 }, mechanic = { -1359.140, -381.607, 2.533 } },
}
local function garage_label(garage)
    if garage.app_name then
        return garage.app_name .. " (" .. garage.name .. ")"
    end
    return garage.name
end

local NEAR_RADIUS = 40 -- garage prompts appear within this distance
local ROOM_RADIUS = 12
local ROOM_Z_TOLERANCE = 3
local CHECK_INTERVAL = 0.5
local HANDOFF_CHECK_INTERVAL = 0.25
local HANDOFF_OUTSIDE = "Keep the merchandise outside."
local HANDOFF_OUTSIDE_LINE = "Park near the mechanic, clear of the garage door."
local HANDOFF_READY = "Secure hand-off. Step out near the mechanic."
local HANDOFF_STORED = "Vehicle compromised."
local HANDOFF_STORED_LINE = "Storage detected. Start with a fresh vehicle."
local EXTERIOR_CAR_MIN, EXTERIOR_CAR_MAX = 5, 30
local EXTERIOR_PED_MAX = 35
local EXTERIOR_Z_TOLERANCE = 4
local EXTERIOR_HANDOFF_RANGE = 30
local GARAGE_HINT_OUTSIDE = "Head inside. There's work waiting."
local GARAGE_HINT_INSIDE = "HOLD LEFT D-PAD  |  Start Chop Job"
local garage_hint = nil
local garage_check_elapsed = CHECK_INTERVAL
local garage_error_logged = {}
local previous_garage_status = nil
local previous_ownership_status = nil

local job = nil
local sold = {}
local pending_removal = nil -- a separate post-payment phase; never call settle_job again
local message = nil
local message_line2 = nil
local message_left = 0
local debug_elapsed = 0
local debug_once = false

-- Custom font is supplied in fonts/ChopJob.ttf beside this script.
local chop_font = vise.ui.load_font("fonts/ChopJob.ttf", 28)

local prompt = { key = nil, age = 0 } -- how long the current prompt has been up

local function say(text, seconds, line2)
    prompt.key = nil -- a new message always starts its own timer
    message, message_left, message_line2 = text, seconds or 6, line2
    vise.log("chop_job: " .. text .. (line2 and (" | " .. line2) or ""))
end

-- The native loader owns its early Debug: mods loaded notification. This script
-- can log at initialization and render only once the Luau HUD callback is available.
vise.log("chop_job: " .. LOAD_MESSAGE .. " loaded [" .. SCRIPT_VERSION .. "]")

local function call(name, sig, ...)
    local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
    if not ok then
        say("Error in " .. name .. " (see log)")
        vise.log(tostring(a))
        return nil
    end
    return a, b, c
end

-- Optional pricing and GPS calls never overwrite the job HUD with an error.
-- All calls below run on the game tick, not HUD drawing or script initialization.
local function optional_native(name, sig, ...)
    if optional_errors[name] then return false end
    local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
    if not ok then
        optional_errors[name] = true
        vise.log("chop_job OPTIONAL: " .. name .. " unavailable: " .. tostring(a))
        return false
    end
    return true, a, b, c
end

local function finite_number(n)
    return type(n) == "number" and n == n and math.abs(n) < 1000000
end

local function quote_vehicle(car, pickup_distance)
    local _, class = optional_native(GET_VEHICLE_CLASS, "h->i32", car)
    local entry = nil
    if type(class) == "number" and class == math.floor(class) and class >= 0 and class <= 29 then
        entry = VEHICLE_PRICES[class]
    end
    job.vehicle_class = entry and entry[1] or "Standard vehicle"
    job.base_pay = entry and entry[2] or math.random(PAY_MIN, PAY_MAX)
    job.pickup_distance = math.floor(pickup_distance + 0.5) -- stable whole-meter quote
    job.distance_bonus = math.min(MAX_DISTANCE_BONUS,
        math.floor(math.max(0, job.pickup_distance - MIN_AWAY) * DISTANCE_BONUS_PER_KM / 1000))
    job.gross_pay = job.base_pay + job.distance_bonus
    job.pay_total = job.gross_pay
    vise.log("chop_job QUOTE: class_id=" .. tostring(class) .. " class=" .. job.vehicle_class
        .. " pickup_m=" .. string.format("%.1f", pickup_distance) .. " base=" .. job.base_pay
        .. " distance_bonus=" .. job.distance_bonus .. " total=" .. job.pay_total)
end

-- Read only, no vehicle damage or engine-state writes. The real GTA VI
-- natives return float health ratios; invalid or unavailable data is ignored.
local function read_health(native, car)
    local ok, value = optional_native(native, "h->f32", car)
    if not ok or not finite_number(value) or value < 0 or value > 1 then
        return nil
    end
    return value
end

local function assess_damage(car)
    local body = read_health(GET_VEHICLE_BODY_HEALTH, car)
    local engine = read_health(GET_VEHICLE_ENGINE_HEALTH, car)
    local condition = nil
    if body ~= nil and engine ~= nil then
        local w = math.max(0, math.min(1, BODY_DAMAGE_WEIGHT))
        condition = body * w + engine * (1 - w)
    else
        -- A single valid sensor is preferable to guessing the other one's health.
        condition = body or engine
    end
    local deduction = 0
    if condition ~= nil then
        local loss_ratio = math.min(math.max(0, math.min(1, MAX_DAMAGE_LOSS)), math.max(0, 1 - condition))
        deduction = math.floor(job.base_pay * loss_ratio + 0.5)
    end
    return {
        body = body, engine = engine, condition = condition, deduction = deduction,
        total = job.gross_pay - deduction
    }
end

-- V1.1: one table for the new features keeps the local count low.
local Extra = {
    SHOW = 3.0, FADE = 1.0, REARM = 45, -- prompt seconds, fade seconds, re-arm distance
    hint_text = nil, hint_garage = nil, hint_age = 0,
    EXIT = "Get back in the car!", EXIT_BIKE = "Get back on the bike!",
    EXIT_LINE = "Can't handle the heat? Hold Left D-pad to quit.",
    -- MAP blip natives as documented by VISE (PC 1.0.2.1); PS5 needs an in-game check.
    ADD = "0x09692FFDAAB262AC", COLOUR = "0xB8122E322D15FD34",
    ROUTE = "0x0CC0B6F6B3F609C7", REMOVE = "0xB8555AB50D3C3625",
    STYLE = 0x1857A152, PINK = 0x0490DEB3, -- BLIP_STYLE_OBJECTIVE (test), COLOR_OBJECTIVE
    blip = nil, dead = {}, verify = nil,
}

-- Independently choose a confirmation and return instruction at accepted pickup.
-- Repeats are intentional: no rotation, forced alternation or HUD-frame rolls.
Extra.pickup_confirmations = {
    "This ride will do.",
    "Good enough.",
    "That'll do nicely.",
    "This one's worth it.",
    "Nice find.",
    "That'll pay.",
    "We've got a winner.",
    "That's the one.",
}
Extra.pickup_returns = {
    "Head back.",
    "Back to the garage.",
    "Bring it to the shop.",
}

function Extra.pickup_prompt()
    return Extra.pickup_confirmations[math.random(1, #Extra.pickup_confirmations)]
        .. " " .. Extra.pickup_returns[math.random(1, #Extra.pickup_returns)]
end

function Extra.drop_blip()
    Extra.verify = nil
    if Extra.slot then
        optional_native("PATH::_STOP_ROUTE_IN_GPS_SLOT", "i32->", Extra.slot)
        Extra.slot = nil
    end
    if Extra.blip then
        Extra.dead[#Extra.dead + 1] = { id = Extra.blip, tries = 0 }
        Extra.blip = nil
    end
end

-- REMOVE_BLIP zeroes the id on success; retry on later ticks if it did not.
function Extra.reap()
    for i = #Extra.dead, 1, -1 do
        local d = Extra.dead[i]
        local buf = buffer.create(4)
        buffer.writei32(buf, 0, d.id)
        local ok = optional_native(Extra.REMOVE, "buf->", buf)
        d.tries = d.tries + 1
        if not ok or buffer.readi32(buf, 0) == 0 or d.tries >= 120 then
            table.remove(Extra.dead, i)
        end
    end
end

-- A mission-style route in its own GPS slot, in our colour. Slot 1 to a blip
-- also shows the distance (VISE 0.9.8+); slot 2 to a point needs VISE 0.5.0+.
function Extra.mission_route(pos)
    Extra.drop_blip()
    local made, blip = optional_native(Extra.ADD, "u32,v3->i32", Extra.STYLE, pos[1], pos[2], pos[3])
    if made and type(blip) == "number" and blip ~= 0 and blip ~= -1 then
        Extra.blip = blip
        local ok, started = optional_native("VISE::_START_GPS_ROUTE_TO_BLIP", "i32,u32,u32,i32->i32",
            1, Extra.PINK, 0, blip)
        if ok and started == 1 then
            Extra.slot = 1
            vise.log("chop_job GPS: pink mission route to blip")
            return true
        end
    end
    Extra.drop_blip()
    local ok, started = optional_native("VISE::_START_GPS_ROUTE", "i32,u32,u32,v3,h->i32",
        2, Extra.PINK, 0, pos[1], pos[2], pos[3], buffer.tostring(buffer.create(16)))
    if ok and started == 1 then
        Extra.slot = 2
        vise.log("chop_job GPS: pink mission route to point")
        return true
    end
    return false
end

function Extra.pink_route(pos)
    Extra.drop_blip()
    local ok, blip = optional_native(Extra.ADD, "u32,v3->i32", Extra.STYLE, pos[1], pos[2], pos[3])
    if not ok or type(blip) ~= "number" or blip == 0 or blip == -1 then return false end
    Extra.blip = blip
    -- Marker only: no route call, so no route line is drawn.
    vise.log("chop_job GPS: pink marker only, blip=" .. blip)
    return true
end

local function set_return_waypoint()
    if not AUTO_WAYPOINT then return false end
    -- This particular native takes three unpacked floats, then one i32 flag.
    -- Do not use the packed v3 argument used by other coordinate natives.
    if Extra.mission_route(job.drop) then
        job.waypoint_requested = false -- leave the player's own waypoint alone
        return true
    end
    if Extra.pink_route(job.drop) then
        job.waypoint_requested = false -- no destination set, nothing to clear
        return true
    end
    local ok = optional_native(SET_WAYPOINT, "f32,f32,f32,i32->", job.drop[1], job.drop[2], job.drop[3], 0)
    job.waypoint_requested = ok
    if ok then
        vise.log("chop_job GPS: return waypoint requested at " .. job.drop[1] .. ", " .. job.drop[2] .. ", " .. job.drop[3])
    end
    return ok
end

local function clear_return_waypoint()
    Extra.drop_blip()
    if not job or not job.waypoint_requested then return end
    -- Only remove the waypoint while it still matches this job. A player or
    -- another mod may have changed it. If reads are unsupported, leave it alone.
    local ok, active = optional_native(WAYPOINT_ACTIVE, "->b")
    if ok and (active == true or active == 1) then
        local read_ok, wx, wy = optional_native(GET_WAYPOINT_COORDS, "->v3")
        if read_ok and finite_number(wx) and finite_number(wy) then
            local dx, dy = wx - job.drop[1], wy - job.drop[2]
            if dx * dx + dy * dy <= 100 then
                optional_native(CLEAR_WAYPOINT, "->")
            end
        end
    end
    job.waypoint_requested = false
end

-- Read-only garage and inventory queries. These use the documented native ABI.
-- Never fall back to proximity or a manual ownership list.
-- Errors are logged once per native; they do not interrupt an active job.
local function garage_native(hash, sig, ...)
    if garage_error_logged[hash] then return nil end
    local ok, value = pcall(vise.native.call, hash, sig, ...)
    if not ok then
        if not garage_error_logged[hash] then
            garage_error_logged[hash] = true
            vise.log("chop_job GARAGE: native unavailable " .. hash .. ": " .. tostring(value))
        end
        return nil
    end
    return value
end

-- Loading-screen / startup HUD phase. The documented scalar camera checks
-- distinguish the gameplay camera from the fly-in / loading phase. The bounded
-- valid-player fallback handles older loader builds where these reads aren't mapped.
local function update_startup(dt)
    if startup_ready then return true end
    startup_valid_time = startup_valid_time + dt
    local cam = garage_native("0xB7CB1BED799F158E", "->b")
    local faded_in = garage_native("0x0430B50DC8065BD9", "->b")
    local camera_ready = (cam == true or cam == 1) and (faded_in == true or faded_in == 1)
    if camera_ready then
        startup_cam_time = startup_cam_time + dt
    else
        startup_cam_time = 0
    end
    if startup_cam_time >= 0.75 or startup_valid_time >= 8 then
        startup_ready = true
        say(STARTUP_MESSAGE, 10, STARTUP_LINE2)
        vise.log("chop_job: gameplay startup (" .. (camera_ready and "camera ready" or "valid-player fallback") .. ")")
    end
    return startup_ready
end

-- One activation per continuous hold. A press made in a vehicle or while
-- loading cannot carry through into an on-foot activation.
local function read_hold_toggle(dt, allowed)
    local down = vise.input.pad_is_down("DPAD_LEFT")
    if not down then
        hold_time, hold_latched = 0, false
        return false
    end
    if not allowed then
        hold_time, hold_latched = 0, true
        return false
    end
    if hold_latched then return false end
    hold_time = hold_time + math.min(math.max(dt, 0), 0.25)
    if hold_time < HOLD_SECONDS then return false end
    hold_latched = true
    return true
end

-- All monetary calls occur in the game tick. _ADD_CASH with zero delta reads
-- the wallet. Use ONLY VISE's game-backed bank transaction API; never write to
-- the raw bank stack, because that can desynchronize BuckMe's transaction ledger.
local function money_native(name, sig, ...)
    if payment_native_errors[name] then return nil end
    local ok, result = pcall(vise.native.call, name, sig, ...)
    if not ok then
        payment_native_errors[name] = true
        vise.log("chop_job PAYMENT: " .. name .. " unavailable: " .. tostring(result))
        return nil
    end
    return result
end

local function valid_money(value)
    return type(value) == "number" and value >= 0 and value <= 999999999
        and value == math.floor(value)
end

local function paid_total()
    return (job.wallet_paid or 0) + (job.bank_paid or 0)
end

local function condition_price_locked()
    return paid_total() > 0 or job.payment_uncertain
end

local function finalize_condition_price()
    if condition_price_locked() then
        -- Reuse the original net quote for partial-payment or uncertain retries.
        return
    end
    local assessment = assess_damage(job.car)
    job.damage_assessment = assessment
    job.damage_preview = assessment
    job.pay_total = assessment.total
    vise.log("chop_job CONDITION: body=" .. tostring(assessment.body)
        .. " engine=" .. tostring(assessment.engine)
        .. " condition=" .. tostring(assessment.condition)
        .. " gross=" .. job.gross_pay .. " damage_loss=" .. assessment.deduction
        .. " net=" .. job.pay_total)
end

local function payment_wait(line1, line2)
    vise.log("chop_job PAYMENT: outstanding=" .. tostring(job.pay_total - paid_total())
        .. " wallet_paid=" .. tostring(job.wallet_paid or 0)
        .. " bank_paid=" .. tostring(job.bank_paid or 0))
    say(line1, 8, line2)
    return false
end

-- The base and distance quote is locked on acquisition; condition is assessed
-- at the verified hand-off and frozen once a credit has been made or is uncertain.
-- Preflight the complete payout so a full bank
-- never silently loses the overflow. If a native partially succeeds, keep an
-- in-memory ledger and retry ONLY the unpaid amount on a later vehicle exit.
local function settle_job()
    job.pay_total = job.pay_total or math.random(PAY_MIN, PAY_MAX)
    job.wallet_paid = job.wallet_paid or 0
    job.bank_paid = job.bank_paid or 0

    if job.payment_uncertain then
        return payment_wait("Payment could not be verified.", "Vehicle retained; check the log.")
    end
    local remaining = job.pay_total - paid_total()
    if remaining <= 0 then return true end

    local wallet_before = money_native("VISE::_ADD_CASH", "u32,i64->i64", WALLET, 0)
    if not valid_money(wallet_before) then
        return payment_wait("Wallet unavailable.", "Vehicle retained; retry later.")
    end
    local wallet_offer = math.min(remaining, math.max(0, WALLET_CAP - wallet_before))
    local bank_needed = remaining - wallet_offer

    if bank_needed > 0 then
        local room = money_native("VISE::_BANK_ROOM", "->i64")
        if not valid_money(room) then
            return payment_wait("BuckMe payment unavailable.", "Vehicle retained; check loader log.")
        elseif room < bank_needed then
            return payment_wait("Insufficient payment capacity.", "Make room; re-enter and exit.")
        end
    end

    if wallet_offer > 0 then
        local wallet_after = money_native("VISE::_ADD_CASH", "u32,i64->i64", WALLET, wallet_offer)
        if wallet_after == -1 then
            return payment_wait("Wallet payment unavailable.", "Vehicle retained; retry later.")
        end
        if not valid_money(wallet_after) or wallet_after < wallet_before
            or wallet_after - wallet_before > wallet_offer then
            job.payment_uncertain = true
            return payment_wait("Wallet payment unverified.", "Vehicle retained; check the log.")
        end
        job.wallet_paid = job.wallet_paid + (wallet_after - wallet_before)
    end

    remaining = job.pay_total - paid_total()
    if remaining > 0 then
        -- Read the room again; the wallet may have accepted less than requested.
        local room = money_native("VISE::_BANK_ROOM", "->i64")
        if not valid_money(room) then
            return payment_wait("BuckMe payment unavailable.", "Vehicle retained; check loader log.")
        elseif room < remaining then
            return payment_wait("Payment incomplete.", "Make room; re-enter and exit.")
        end

        -- _BANK_CREDIT returns the amount accepted (not the new bank balance).
        local credited = money_native("VISE::_BANK_CREDIT", "i64->i64", remaining)
        if credited == -1 then
            return payment_wait("BuckMe payment unavailable.", "Vehicle retained; retry later.")
        end
        if not valid_money(credited) or credited > remaining then
            job.payment_uncertain = true
            return payment_wait("Bank payment unverified.", "Vehicle retained; check the log.")
        end
        job.bank_paid = job.bank_paid + credited
    end

    if paid_total() ~= job.pay_total then
        return payment_wait("Payment incomplete.", "Re-enter and exit to retry.")
    end
    vise.log("chop_job PAYMENT: complete, cash=" .. job.wallet_paid .. ", BuckMe=" .. job.bank_paid)
    return true
end

local function dist_sq(x, y, z, pos)
    local dx, dy, dz = x - pos[1], y - pos[2], z - pos[3]
    return dx * dx + dy * dy + dz * dz
end

local function known_interior(id)
    return type(id) == "number" and id > 0
end

-- Read-only scalar inventory natives (GTA VI 1.0.2.1, VISE native reference).
-- See https://letilav0.github.io/VISE/ : character inventory and item quantity.
-- See https://gta6.gg/natives/0x5C09919CEC2DCB5D/ : current ped inventory.
-- Ownership reads are scalar. Exact-GUID record APIs are isolated below.
local GET_PED_INVENTORY = "0x5C09919CEC2DCB5D"
local GET_CHARACTER_INVENTORY = "0x1D700EA3D8997483"
local GET_ITEM_QUANTITY = "0x0368842118780FA2"

local function inventory_id(value)
    -- The game's inventory IDs may be negative signed i32 values (e.g. C0000003).
    -- Accept signed/unsigned 32-bit representations only. -1 and 0 are invalid.
    if type(value) ~= "number" or value ~= math.floor(value)
        or value < -2147483648 or value > 4294967295 then return nil end
    if value > 2147483647 then value = value - 4294967296 end
    if value == 0 or value == -1 then return nil end
    return value
end

local function property_count(inv, garage)
    if not inv then return nil end
    local count = garage_native(GET_ITEM_QUANTITY, "i32,u32,b->i64", inv, garage.property, false)
    -- A garage is a single property item. Accept only plausible non-negative integer counts.
    if type(count) ~= "number" or count ~= math.floor(count)
        or count < 0 or count > 1024 then return nil end
    return count
end

local function owns_garage(ped, garage)
    local current = inventory_id(garage_native(GET_PED_INVENTORY, "h->i32", ped))
    if not current then return false, "player inventory unavailable" end
    local count = property_count(current, garage)
    local detail = "inventory=" .. tostring(current) .. ", quantity=" .. tostring(count)
    if count and count > 0 then return true, detail end
    if count == nil then return false, detail .. " (ownership unverified)" end

    -- Homestead treats a garage owned by either protagonist as owned.
    -- Query character slots 0/1, but only trust the second inventory if one
    -- of the returned IDs matches the currently played character's live ID.
    -- If unsupported or the mapping cannot be corroborated, do not guess.
    local first = inventory_id(garage_native(GET_CHARACTER_INVENTORY, "i32->i32", 0))
    local second = inventory_id(garage_native(GET_CHARACTER_INVENTORY, "i32->i32", 1))
    local other = nil
    if first == current and second ~= current then other = second
    elseif second == current and first ~= current then other = first end
    if other then
        local other_count = property_count(other, garage)
        detail = detail .. ", partner inventory=" .. tostring(other) .. ", quantity=" .. tostring(other_count)
        return other_count ~= nil and other_count > 0, detail
    end
    return false, detail .. ", partner inventory unavailable/unverified"
end

-- Read only the exact vehicle's inventory link. No stored vehicle is mutated.
local RECORD_LINK = "0x55B7A478431ADA8F"
local ZERO_GUID = string.rep("\0",16)
local record_errors = {}
local sale_review_required = false
local function record_log(s) vise.log("chop_job EXTERIOR: " .. s) end
local function complete_guid(s)
    return type(s)=="string" and #s==16 and s:sub(1,8)~=ZERO_GUID:sub(1,8)
        and s:sub(9,16)~=ZERO_GUID:sub(9,16)
end
local function record_native(hash,sig,...)
    if record_errors[hash] then return false,nil end
    local ok,v=pcall(vise.native.call,hash,sig,...)
    if not ok then
        record_errors[hash]=true
        record_log("native unavailable "..hash..": "..tostring(v))
        return false,nil
    end
    return true,v
end
local function read_link(car)
    if type(car)~="string" or #car~=16 or car==ZERO_GUID then return "unknown" end
    local ok,status,inv,guid=pcall(function()
        local code,key=buffer.create(16),buffer.create(32)
        if not record_native(RECORD_LINK,"h,buf,buf->",car,code,key) then return "unknown" end
        local c=buffer.readu32(code,0)
        local raw=buffer.tostring(key):sub(1,16)
        if c==0 and raw==ZERO_GUID then return "none" end
        if c==0xFFFFFFFF and raw==ZERO_GUID then return "transition" end
        local id=inventory_id(c)
        if id and complete_guid(raw) then return "linked",id,raw end
        return "unknown"
    end)
    if not ok then return "unknown" end
    return status,inv,guid
end

-- Choose a known standalone garage ONLY by proximity, then check the live inventory.
-- The owned status is not persisted or cached: purchasing, switching a character,
-- or changing a save takes effect on the next check. The activation button forces
-- a fresh check. Interior membership remains independently mandatory.
local function garage_status(ped, x, y, z)
    local nearest, nearest_distance = nil, NEAR_RADIUS * NEAR_RADIUS
    for _, garage in ipairs(GARAGES) do
        local d = math.min(dist_sq(x, y, z, garage.entrance), dist_sq(x, y, z, garage.room))
        if d <= nearest_distance then
            nearest, nearest_distance = garage, d
        end
    end
    if not nearest then
        previous_ownership_status = nil
        return nil, false, "away"
    end
    local owned, ownership_detail = owns_garage(ped, nearest)
    local ownership_state = garage_label(nearest) .. " property=" .. string.format("0x%08X", nearest.property)
        .. " owned=" .. tostring(owned) .. " (" .. ownership_detail .. ")"
    if ownership_state ~= previous_ownership_status then
        previous_ownership_status = ownership_state
        vise.log("chop_job OWNERSHIP: " .. ownership_state)
    end
    if not owned then return nil, false, "ownership unverified or not owned" end

    if dist_sq(x, y, z, nearest.room) > ROOM_RADIUS * ROOM_RADIUS
        or math.abs(z - nearest.room[3]) > ROOM_Z_TOLERANCE then
        return nearest, false, "near entrance"
    end

    local actual = garage_native("0xA89B909E4BE89767", "h->i32", ped)
    if not known_interior(actual) then
        return nearest, false, "ped interior=" .. tostring(actual)
    end
    local room = nearest.room
    local expected = garage_native("0xA3B96F8F322C9361", "v3->i32", room[1], room[2], room[3])
    local inside = known_interior(expected) and actual == expected

    return nearest, inside, "ped interior=" .. tostring(actual) .. ", garage interior=" .. tostring(expected)
end

local function update_garage_hint(garage, inside, in_vehicle, detail)
    if garage then Extra.hint_garage = garage end
    local state = garage and (garage_label(garage) .. ":" .. tostring(inside) .. " (" .. detail .. ")") or "none"
    if state ~= previous_garage_status then
        previous_garage_status = state
        vise.log("chop_job GARAGE: " .. state)
    end
    if not garage then
        garage_hint = nil
    elseif inside and not in_vehicle then
        garage_hint = GARAGE_HINT_INSIDE
    elseif inside then
        garage_hint = "Exit your vehicle to start the Chop Job."
    else
        garage_hint = GARAGE_HINT_OUTSIDE
    end
end

-- The return is bound to the exact garage selected at activation, not any
-- nearby property or the former 20 m drop-off radius.
local function near_job_garage(x, y, z)
    local garage = job.garage
    return math.min(dist_sq(x, y, z, garage.room), dist_sq(x, y, z, garage.entrance))
        <= EXTERIOR_PED_MAX * EXTERIOR_PED_MAX
end

local function within_garage_room(x, y, z)
    if not (finite_number(x) and finite_number(y) and finite_number(z)) then return false end
    local room = job.garage.room
    return dist_sq(x, y, z, room) <= ROOM_RADIUS * ROOM_RADIUS
        and math.abs(z - room[3]) <= ROOM_Z_TOLERANCE
end

-- For recorded mechanic locations, real exterior state and the local radius
-- define the hand-off. The room-to-door vector is only a fallback for a
-- garage without a recorded contact; it is not a valid side-of-road test.
-- Car clearance from the door remains mandatory to avoid saved parking.
local function front_direction(garage)
    local dx=garage.entrance[1]-garage.room[1]
    local dy=garage.entrance[2]-garage.room[2]
    local d=math.sqrt(dx*dx+dy*dy)
    if d<3 then return nil end
    return dx/d,dy/d
end
local function exterior_waypoint(garage)
    if garage.mechanic then
        local m=garage.mechanic
        return {m[1],m[2],m[3]}
    end
    local x,y=front_direction(garage)
    local e=garage.entrance
    if not x then return {e[1],e[2],e[3]} end
    return {e[1]+x*9,e[2]+y*9,e[3]}
end
local function exterior_position(garage,x,y,z,is_car)
    if not finite_number(x) or not finite_number(y) or not finite_number(z) then return false,"position unavailable" end
    local ent=garage.entrance
    local dx,dy=x-ent[1],y-ent[2]
    local d=math.sqrt(dx*dx+dy*dy)
    if math.abs(z-ent[3])>EXTERIOR_Z_TOLERANCE then return false,"wrong elevation" end
    if d>(is_car and EXTERIOR_CAR_MAX or EXTERIOR_PED_MAX) then return false,"outside garage radius" end
    if is_car and d<EXTERIOR_CAR_MIN then return false,"too close to garage door" end
    local spot=garage.mechanic
    if spot then
        -- The side of the entrance no longer matters at a mapped contact.
        -- Still keep the car local to both garage and recorded mechanic.
        if is_car and (x-spot[1])^2+(y-spot[2])^2>25^2 then
            return false,"too far from recorded mechanic"
        end
        return true
    end
    local nx,ny=front_direction(garage)
    if nx and dx*nx+dy*ny<(is_car and 3 or 0.5) then return false,"outside garage front approach" end
    return true
end
local function verified_handoff(ctx,ped,car,x,y,z,vx,vy,vz)
    if ctx.storage_seen then return false,"car previously entered storage/interior" end
    if ped~=ctx.record_ped or inventory_id(garage_native(GET_PED_INVENTORY,"h->i32",ped))~=ctx.record_inv then
        return false,"player inventory changed"
    end
    local a,pi=optional_native("0xA89B909E4BE89767","h->i32",ped)
    local b,vi=optional_native("0xA89B909E4BE89767","h->i32",car)
    local link=read_link(car)
    -- A car observed inside or with an inventory link cannot qualify later,
    -- even if its link returns zero. It may already have an old parking record.
    if (b and known_interior(vi)) or link=="linked" then
        ctx.storage_seen=true
        record_log("REJECTED: vehicle entered interior or acquired an inventory link")
        return false,"car previously entered storage/interior"
    end
    if not a or not b or pi~=0 or vi~=0 then return false,"player or car not verified exterior" end
    if link~="none" then return false,"vehicle link "..tostring(link) end
    local p,pwhy=exterior_position(ctx.garage,x,y,z,false)
    if not p then return false,"player "..pwhy end
    local c,cwhy=exterior_position(ctx.garage,vx,vy,vz,true)
    if not c then return false,"vehicle "..cwhy end
    local dx,dy,dz=x-vx,y-vy,z-vz
    if dx*dx+dy*dy+dz*dz>EXTERIOR_HANDOFF_RANGE^2 then return false,"player not close to target" end
    return true,"exterior verified; no inventory link"
end

local function empty_vehicle(car)
    local a, free = optional_native(IS_VEHICLE_SEAT_FREE, "h,i32->b", car, -1)
    local b, passengers = optional_native(GET_VEHICLE_NUMBER_OF_PASSENGERS, "h->i32", car)
    return a and (free == true or free == 1) and b and passengers == 0
end

local function payout_line()
    local assessment = condition_price_locked() and job.damage_assessment or job.damage_preview
    if assessment then
        if assessment.condition == nil then
            return "Payout $" .. assessment.total .. " | Condition unknown"
        elseif assessment.deduction > 0 then
            return "Payout $" .. assessment.total .. " | Damage -$" .. assessment.deduction
        end
    end
    return "Payout $" .. (assessment and assessment.total or job.pay_total) .. " | Distance +$" .. job.distance_bonus
end

local function set_handoff_state(state, detail)
    if job.handoff_state == state and job.handoff_detail == detail then return end
    local changed = job.handoff_state ~= state
    job.handoff_state, job.handoff_detail = state, detail
    vise.log("chop_job HANDOFF: " .. tostring(state) .. " " .. tostring(detail))
    if changed then
        if state == "ready" then
            say(HANDOFF_READY, 6, payout_line())
        elseif state == "outside" then
            say(HANDOFF_OUTSIDE, 6, HANDOFF_OUTSIDE_LINE)
        elseif state == "stored" then
            say(HANDOFF_STORED, 8, HANDOFF_STORED_LINE)
        end
    end
end

local function reset_handoff_sample()
    if not job then return end
    job.damage_preview = nil
    job.inside = nil
    job.handoff_verified = false
    job.handoff_room_sampled = false
    job.handoff_elapsed = 0
    job.handoff_state = nil
    job.handoff_detail = nil
end

-- Post-payment fade lifecycle. These natives are dispatched on the game tick
-- with a non-blocking timer; no WAIT, sleeps, memory writes or render callbacks.
local function receipt_line(removal)
    return "Cash $" .. removal.cash .. "  |  BuckMe $" .. removal.bank
end

local function finish_removal(removed, detail, early)
    local r = pending_removal
    if not r then return end
    pending_removal = nil
    garage_hint = nil
    garage_check_elapsed = CHECK_INTERVAL
    vise.log("chop_job REMOVAL: " .. detail)
    if early then
        -- Do not present engine/other-mod despawn as a successful timed deletion.
        say("Payment secured. Vehicle disappeared.", 8, "Removed before timed fade.")
    elseif removed then
        local result = "Sale complete: +$" .. r.pay .. " (exterior hand-off)"
        if r.damage then
            if r.damage.deduction > 0 then
                result = "Sale complete: +$" .. r.pay .. " | Damage -$" .. r.damage.deduction
            elseif r.damage.condition == nil then
                result = "Sale complete: +$" .. r.pay .. " (condition unknown)"
            end
        end
        say(result, 8, receipt_line(r))
    else
        say("Payment secured. Removal unverified.", 8, "Vehicle retained; check the log.")
    end
end

local function restore_opacity(r)
    if not r.alpha_changed then return end
    -- Try once even if the fade native has failed, so a surviving car is not
    -- intentionally left invisible. Do not loop/retry a failed visual native.
    local ok, err = pcall(vise.native.call, SET_ENTITY_ALPHA, "h,i32,b->", r.car, r.original_alpha, false)
    if ok then
        r.last_alpha = r.original_alpha
        r.alpha_changed = false
    else
        vise.log("chop_job REMOVAL: opacity restore failed: " .. tostring(err))
        r.fade_enabled = false
    end
end

-- Use an independent monotonic clock for the slow fade.
local function clock_ms(source)
    if source == "system" or source == "game" then
        local hash = source == "system" and GET_SYSTEM_TIME or GET_GAME_TIMER
        local ok, result = optional_native(hash, "->i32")
        if ok and type(result) == "number" and result == math.floor(result)
            and result >= -2147483648 and result < 4294967296 then
            return result % 4294967296
        end
    elseif source == "luau" and type(os) == "table" and type(os.clock) == "function" then
        local ok, result = pcall(os.clock)
        if ok and type(result) == "number" and result >= 0 and result < 1000000000000 then
            return math.floor(result * 1000) % 4294967296
        end
    end
    return nil
end

local function choose_removal_clock(r, skip)
    for _, source in ipairs({"system", "game", "luau"}) do
        if source ~= skip then
            local now = clock_ms(source)
            if now ~= nil then
                r.clock_source, r.clock_last = source, now
                vise.log("chop_job REMOVAL: timer=" .. source .. " start_ms=" .. tostring(now))
                return
            end
        end
    end
    r.clock_source, r.clock_last = "capped_tick", nil
    vise.log("chop_job REMOVAL: clock unavailable; conservative tick fallback")
end

local function removal_delta(r, dt)
    if r.clock_source == "capped_tick" then
        -- Even on a loader with unexpected dt units, advance no more than
        -- one 60fps frame per callback. Native clocks are preferred.
        return math.min(math.max(dt, 0), 1 / 60)
    end
    local now = clock_ms(r.clock_source)
    if now == nil then
        choose_removal_clock(r, r.clock_source)
        return 0
    end
    local delta = (now - r.clock_last) % 4294967296
    r.clock_last = now
    -- A clock reset/backward movement is not elapsed time.
    if delta > 100000 then
        vise.log("chop_job REMOVAL: clock discontinuity; ignored")
        return 0
    end
    return math.min(delta / 1000, 0.25)
end

local function claim_paid_vehicle(r)
    if type(r.car) ~= "string" or #r.car ~= 16 then
        return false, "invalid entity handle length"
    end
    local ok, err = pcall(vise.native.call, "ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", r.car, true, true)
    if not ok then
        vise.log("chop_job REMOVAL: mission claim error: " .. tostring(err))
        return false, tostring(err)
    end
    local check_ok, claimed = optional_native(IS_MISSION_ENTITY, "h->b", r.car)
    vise.log("chop_job REMOVAL: mission claim requested, verified=" .. tostring(check_ok and claimed))
    -- Some loaders cannot query mission status; retain the old claim ABI.
    return true, nil, not check_ok or claimed == true or claimed == 1
end

-- Sell BEFORE the game has a chance to park the vehicle. Once the full
-- wallet/BuckMe payment is secured, fade only the exact unlinked vehicle.
local function live_entity(h)
    local ok,v=pcall(vise.native.call,"ENTITY::DOES_ENTITY_EXIST","h->b",h)
    if not ok or (v~=true and v~=false and v~=0 and v~=1) then return nil end
    return v==true or v==1
end
-- Tracked VISE spawns, from the loader's vise_own.cpp and Luau cookbook.
-- These are 64-bit MurmurHash3 model keys from the Kerosene ped catalogue,
-- NOT GTA V model hashes. Only the validated exact spawned handle is adopted.
local MECHANIC_MODELS={"0x203B84A16BA6BC77","0x8B334A8E4B5B476B","0xE65C5497B493ED90"}
local CONTACT_SPAWN_RANGE=65
local CONTACT_TALK_RANGE=3.5
local CONTACT_MODEL="0x6DEF2C9A2589560C"
local CONTACT_IS_PED="0xD225B15A307E896E"
local CONTACT_DEAD="0x18AFB44582A4E077"
local CONTACT_VISIBLE="0x37B27ED0E86B4B03"
local CONTACT_FREEZE="0x294E68AB82610485"
local CONTACT_DELETE="0x066C9A3A33F10EBF"
local CONTACT_FOCUS="0x3CD0DB1EC11E0857"
-- Named ABI in the supplied ViceHook SDK. These are read-only queries.
local CONTACT_FORWARD="0xA44F6468DBED263F"
local CONTACT_HOLSTERED="0x272EFAD142263DCA"
local CONTACT_SCREEN="0x3374F13934AF2850"
local CONTACT_FALLBACK_SECONDS=0.75
local CONTACT_GROUND="0x9CE61954D5D63565"
local CONTACT_VALID_MODEL="0x292E82253C0F6216"
local SPAWN="VISE::_CREATE_PED_TRACKED"
local RESULT="VISE::_CREATE_RESULT"
local RELEASE="VISE::_CREATE_RELEASE"
local contact=nil
local contact_poll=0
local contact_error=nil
local contact_hint=nil
local contact_detail=nil
local contact_label=nil
local contact_l2=false
local talk_latched=true
local fallback_active=false
local fallback_held=0
local function reset_talk()
    talk_latched=true;fallback_active=false;fallback_held=0
end
local function contact_log(s) vise.log("chop_job MECHANIC: "..s) end
local function handle_ok(h)
    return type(h)=="string" and #h==16 and h~=ZERO_GUID
end
local function model_equal(a,b)
    return type(a)=="string" and a:lower()==b:lower()
end
local function same_contact(c,ped)
    if not c or not handle_ok(c.handle) or c.handle==ped or live_entity(c.handle)~=true then return false end
    local a,isped=optional_native(CONTACT_IS_PED,"h->b",c.handle)
    local b,model=optional_native(CONTACT_MODEL,"h->u64",c.handle)
    return a and (isped==true or isped==1) and b and model_equal(model,c.model)
end
local function cleanup_contact(ped)
    local c=contact
    if not c then return end
    -- Never identify/modify an ambient NPC by location or by model alone.
    if same_contact(c,ped) then
        local claimed=optional_native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",c.handle,true,true)
        local verified,mission=optional_native(IS_MISSION_ENTITY,"h->b",c.handle)
        if claimed and verified and (mission==true or mission==1) then
            local ok,err=pcall(vise.native.call,CONTACT_DELETE,"buf->",buffer.fromstring(c.handle))
            contact_log("exact contact cleanup dispatched="..tostring(ok)..(ok and "" or " "..tostring(err)))
            -- If deletion is refused, do not leave a frozen citizen behind.
            if live_entity(c.handle)==true then
                optional_native(SET_ENTITY_ALPHA,"h,i32,b->",c.handle,255,false)
                optional_native(CONTACT_FREEZE,"h,b->",c.handle,false)
                optional_native("0xC9AB631CDA6A22BD","buf->",buffer.fromstring(c.handle))
            end
        else
            optional_native(SET_ENTITY_ALPHA,"h,i32,b->",c.handle,255,false)
            optional_native(CONTACT_FREEZE,"h,b->",c.handle,false)
            optional_native("0xC9AB631CDA6A22BD","buf->",buffer.fromstring(c.handle))
        end
    end
    contact=nil
end
-- After a job ends the mechanic fades out, then gets the usual checked cleanup.
local Leave={seconds=3.0,contact=nil,settle_timeout=6.0,settle_samples=3,
    falling="0x0E3B205C046D5EFD",ragdoll="0xA7E3A4AAB81B1688"}
-- One table keeps the script under Luau's limit of 200 local variables.
function Leave.finish(ped)
    local current=contact
    contact=Leave.contact;Leave.contact=nil
    cleanup_contact(ped)
    contact=current
end
function Leave.start(ped)
    if not contact or not contact.ready then return cleanup_contact(ped) end
    if Leave.contact then Leave.finish(ped) end
    Leave.contact=contact;Leave.contact.faded=0;contact=nil
end
function Leave.appear(dt,ped)
    local c=contact
    if not c or not c.faded_in then return end
    c.faded_in=c.faded_in+math.min(math.max(dt,0),0.25)
    local alpha=math.floor(255*math.min(1,c.faded_in/Leave.seconds)+0.5)
    local ok=same_contact(c,ped) and optional_native(SET_ENTITY_ALPHA,"h,i32,b->",c.handle,alpha,false)
    c.alpha=alpha
    if not ok or alpha>=255 then c.faded_in=nil end
end
function Leave.face(x,y,z)
    local c=contact
    if not c or not c.ready then return end
    local ok,mx,my,mz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",c.handle,true)
    if not ok then return end
    local dx,dy=x-mx,y-my
    local d2=dx*dx+dy*dy+(z-mz)^2
    if d2<0.25 or d2>10^2 then return end
    local heading=math.atan2 and math.atan2(-dx,dy) or math.atan(-dx,dy)
    optional_native("ENTITY::SET_ENTITY_HEADING","h,f32->",c.handle,heading)
end
function Leave.update(dt,ped)
    local c=Leave.contact
    if not c then return end
    c.faded=c.faded+math.min(math.max(dt,0),0.25)
    local alpha=math.floor((c.alpha or 255)*math.max(0,1-c.faded/Leave.seconds)+0.5)
    local ok=same_contact(c,ped) and optional_native(SET_ENTITY_ALPHA,"h,i32,b->",c.handle,alpha,false)
    if not ok or c.faded>=Leave.seconds then Leave.finish(ped) end
end
local function contact_fail(why)
    contact_error=why
    contact_log(why)
end
-- A recorder stores the player's entity origin, not necessarily the floor.
-- Query a short downward ground ray at that exact XY. Never use an arbitrary
-- fixed Z subtraction, a high roof, a wildly different level, or zero output.
function Leave.floor(x,y,reference)
    if not finite_number(x) or not finite_number(y) or not finite_number(reference) then return nil end
    local best=nil
    for _,height in ipairs({1.5,4.0,10.0}) do
        local zbuf,normal=buffer.create(16),buffer.create(16)
        local ok,found=optional_native(CONTACT_GROUND,"v3,buf,buf->b",x,y,reference+height,zbuf,normal)
        if ok and (found==true or found==1) then
            local read,z=pcall(buffer.readf32,zbuf,0)
            if read and finite_number(z) and z>=reference-3.0 and z<=reference+0.25 then
                -- Use the lowest plausible local surface. A taller hit may be a roof.
                if not best or z<best then best=z end
            end
        end
    end
    return best
end
function Leave.begin_ground(c)
    c.placing=true;c.place_age=0;c.ground_samples=0;c.last_place=nil
    c.ground_z=c.pos[6] or (c.pos[5]=="ground ray" and c.pos[3] or nil)
    c.reference_z=c.pos[7] or c.pos[3]
    c.alpha=0
    contact_log(string.format("GROUND settling invisible, unfrozen; requested Z=%.2f reference=%.2f floor=%s",
        c.pos[3],c.reference_z,c.ground_z and string.format("%.2f",c.ground_z) or "unavailable"))
end
function Leave.ground_step(c,ped,ctx,elapsed)
    -- Only the mechanic belonging to this exact job may be placed/frozen.
    if not same_contact(c,ped) then
        ctx.contact_failed=true;contact_fail("GROUND tracked mechanic identity lost")
        cleanup_contact(ped);return
    end
    c.place_age=c.place_age+elapsed
    local ok,mx,my,mz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",c.handle,true)
    local interior=garage_native("0xA89B909E4BE89767","h->i32",c.handle)
    local dead_ok,dead=optional_native(CONTACT_DEAD,"h->b",c.handle)
    local falling_ok,falling=optional_native(Leave.falling,"h->b",c.handle)
    local ragdoll_ok,ragdoll=optional_native(Leave.ragdoll,"h->b",c.handle)
    local still_ok=ok and finite_number(mx) and finite_number(my) and finite_number(mz)
    local reason="position unavailable"
    if still_ok then
        local dx,dy=mx-c.pos[1],my-c.pos[2]
        local within=dx*dx+dy*dy<=2.0^2
        if not c.ground_z then c.ground_z=Leave.floor(mx,my,c.reference_z) end
        local floor_delta=c.ground_z and (mz-c.ground_z) or nil
        local reference_delta=mz-c.reference_z
        -- A ped's reported origin can sit around a metre above the pavement.
        -- Require physically settled samples at a plausible level, not simply
        -- 'not falling' at an arbitrary altitude. When ray unavailable, use the
        -- user's recorded elevation and require an actual negative falling read.
        local height_ok
        if floor_delta then
            height_ok=floor_delta>=-0.25 and floor_delta<=1.30
        else
            height_ok=falling_ok and (falling==false or falling==0)
                and reference_delta>=-1.30 and reference_delta<=1.20
        end
        local not_falling=not falling_ok or falling==false or falling==0
        local not_ragdoll=not ragdoll_ok or ragdoll==false or ragdoll==0
        local stable=c.last_place and dist_sq(mx,my,mz,c.last_place)<=0.12^2
        c.last_place={mx,my,mz}
        if interior~=0 then reason="interior="..tostring(interior)
        elseif not within or not exterior_position(ctx.garage,mx,my,mz,not ctx.garage.mechanic) then reason="moved outside recorded placement area"
        elseif not dead_ok or (dead~=false and dead~=0) then reason="ped not verified alive"
        elseif not height_ok then reason="height not at pavement"
        elseif not not_falling or not not_ragdoll then reason="still falling/ragdoll"
        elseif not stable then reason="waiting for stable samples"
        else
            reason="grounded samples"
            c.ground_samples=c.ground_samples+1
            if c.ground_samples>=Leave.settle_samples and c.place_age>=0.75 then
                -- Only now hold the already landed mechanic in place.
                local frozen=optional_native(CONTACT_FREEZE,"h,b->",c.handle,true)
                if not frozen then
                    ctx.contact_failed=true;contact_fail("GROUND freeze failed after landing");cleanup_contact(ped);return
                end
                c.placing=nil;c.ready=true;c.faded_in=0;c.alpha=0
                contact_log(string.format("GROUND verified: entity Z=%.2f floor=%s stable samples=%d; freezing after landing",
                    mz,c.ground_z and string.format("%.2f",c.ground_z) or "recorded elevation",c.ground_samples))
                contact_log("mechanic ready at "..garage_label(ctx.garage).." model="..c.model)
                return
            end
        end
        if reason~="grounded samples" then c.ground_samples=0 end
    else
        c.ground_samples=0;c.last_place=nil
    end
    if c.place_reason~=reason then
        c.place_reason=reason
        contact_log("GROUND waiting: "..reason..(still_ok and string.format(" (ped Z=%.2f)",mz) or ""))
    end
    if c.place_age>=Leave.settle_timeout then
        ctx.contact_failed=true
        contact_fail("GROUND timeout; removing exact mechanic rather than freezing him in the air. Check recorded spot.")
        cleanup_contact(ped)
    end
end
-- Exterior spawn selection: first require a live exterior player sample.
-- Prefer a real ground ray. On loaders where ground rays are unavailable,
-- the mapped entrance height may be used only near a matching live exterior
-- sample AND after checking the candidate's interior ID and clearance.
local function contact_position(ctx,ped,x,y,z,in_vehicle)
    local e=ctx.garage.entrance
    local pi=garage_native("0xA89B909E4BE89767","h->i32",ped)
    if pi~=0 then return nil,"player interior="..tostring(pi) end
    if not exterior_position(ctx.garage,x,y,z,false) then
        return nil,"waiting for player on the exterior approach"
    end
    local nx,ny=front_direction(ctx.garage)
    if not nx then
        local dx,dy=x-e[1],y-e[2]
        local d=math.sqrt(dx*dx+dy*dy)
        if d<6 then return nil,"entrance direction uncertain" end
        nx,ny=dx/d,dy/d
    end
    -- A hand-picked spot (mechanic = {x,y,z} in GARAGES) beats any guessing.
    local spot=ctx.garage.mechanic
    if spot then
        if not finite_number(spot[1]) or not finite_number(spot[2]) or not finite_number(spot[3]) then
            return nil,"invalid recorded mechanic coordinates"
        end
        local heading=math.atan2 and math.atan2(-nx,ny) or math.atan(-nx,ny)
        local floor=Leave.floor(spot[1],spot[2],spot[3])
        -- Preserve recorder X/Y exactly. Prefer measured pavement Z; otherwise
        -- the recorded origin is only an initial spawn estimate. The physics
        -- settling gate below must still confirm landing before visibility.
        if floor then
            return {spot[1],spot[2],floor+0.10,heading,"recorded XY + ground ray",floor,spot[3]}
        end
        return {spot[1],spot[2],spot[3],heading,"recorded spot (awaiting physical landing)",nil,spot[3]}
    end
    -- Before the theft, the player may be leaving in a personal vehicle.
    -- Never pass a nil or stale vehicle handle to the optional native.
    local car=ctx.car
    if in_vehicle then
        local ok,h=optional_native("PED::GET_VEHICLE_PED_IS_USING","h->h",ped)
        if not ok or not h then return nil,"current vehicle unavailable" end
        car=h
    end
    local vx,vy,vz
    if car and live_entity(car)==true then
        local ok
        ok,vx,vy,vz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",car,true)
        if not ok or not finite_number(vx) or not finite_number(vy) or not finite_number(vz) then
            return nil,"vehicle position unavailable"
        end
    elseif in_vehicle or car then return nil,"vehicle unavailable" end
    local failures={}
    local function reject(reason) failures[reason]=(failures[reason] or 0)+1 end
    local function try_height(tx,ty,gz,source,proven_outdoor)
        if not exterior_position(ctx.garage,tx,ty,gz,true) then reject("height/approach");return nil end
        local int=garage_native("0xA3B96F8F322C9361","v3->i32",tx,ty,gz)
        if int~=0 and not proven_outdoor then reject("candidate interior="..tostring(int));return nil end
        if (x-tx)^2+(y-ty)^2<16 then reject("player clearance");return nil end
        if vx and (vx-tx)^2+(vy-ty)^2<16 then reject("vehicle clearance");return nil end
        local heading=math.atan2 and math.atan2(-nx,ny) or math.atan(-nx,ny)
        return {tx,ty,gz,heading,source}
    end
    local candidates={}
    for _,offset in ipairs({{3.5,4.5},{3.5,-4.5},{4,5.5},{4,-5.5},{5,4},{5,-4},{6,6},{6,-6},
        {9,4},{9,-4},{12,5},{12,-5},{7,6},{7,-6}}) do
        local tx,ty=e[1]+nx*offset[1]-ny*offset[2],e[2]+ny*offset[1]+nx*offset[2]
        candidates[#candidates+1]={tx,ty}
    end
    -- Try realistic ray heights first, with the mapped elevation as a
    -- sanity check. A failed ground query is not treated as a zero height.
    for _,p in ipairs(candidates) do
        local tx,ty=p[1],p[2]
        for _,probe in ipairs({e[3]+15,1000}) do
            local zbuf,normal=buffer.create(16),buffer.create(16)
            local ok,found=optional_native(CONTACT_GROUND,"v3,buf,buf->b",tx,ty,probe,zbuf,normal)
            if ok and (found==true or found==1) then
                local bz,gz=pcall(buffer.readf32,zbuf,0)
                if bz and finite_number(gz) and math.abs(gz-e[3])<=2.5 then
                    local result=try_height(tx,ty,gz,"ground ray")
                    if result then return result end
                else reject("ground height invalid") end
            else reject("ground ray unavailable") end
        end
    end
    -- Fallback: entrance elevation must agree with the observed exterior
    -- player height. Require a close witness, never place from afar or
    -- in a known interior. This does not change the sale's own checks.
    if math.abs(z-e[3])<=1.5 then
        for _,p in ipairs(candidates) do
            local tx,ty=p[1],p[2]
            if (x-tx)^2+(y-ty)^2<=15^2 then
                local result=try_height(tx,ty,e[3],"entrance height + live exterior witness")
                if result then return result end
            else reject("exterior witness too far") end
        end
    else reject("exterior witness height mismatch") end
    -- Some garages report the pavement outside as part of their interior. The
    -- player is verified outdoors here (interior 0), so try beside the player.
    -- The spawned mechanic is still checked with his own interior afterwards.
    if (x-e[1])^2+(y-e[2])^2<=15^2 then
        for _,o in ipairs({{0,4.5},{0,-4.5},{2,5},{2,-5},{3,6.5},{3,-6.5}}) do
            local tx,ty=x+nx*o[1]-ny*o[2],y+ny*o[1]+nx*o[2]
            local result=try_height(tx,ty,z,"beside the outdoor player",true)
            if result then return result end
        end
    end
    local reasons={}
    for reason,n in pairs(failures) do reasons[#reasons+1]=reason..":"..n end
    table.sort(reasons)
    return nil,table.concat(reasons,", ")
end
local function contact_tick(dt,ped,x,y,z,in_vehicle)
    Leave.update(dt,ped)
    Leave.appear(dt,ped)
    contact_poll=contact_poll+math.min(math.max(dt,0),0.25)
    if contact_poll<0.25 then return end
    local elapsed=contact_poll
    contact_poll=0
    if contact and contact.ready and same_contact(contact,ped) then Leave.face(x,y,z) end
    local ctx=job or (pending_removal and pending_removal.contact_ctx)
    if contact and contact.req then
        if contact.unknown then return end
        local ok,state,h=pcall(vise.native.call,RESULT,"u32->i32,h",contact.req)
        if not ok then
            if ctx then ctx.contact_failed=true end
            contact_fail("tracked spawn result unavailable; no sale")
            -- Do not retry spawning while a request has an unknown outcome.
            contact.unknown=true
            return
        end
        if state==1 then return end
        local released,err=pcall(vise.native.call,RELEASE,"u32->",contact.req)
        contact_log("spawn result="..tostring(state).." token released="..tostring(released))
        contact.req=nil
        if state~=2 or not handle_ok(h) then
            contact=nil
            if ctx then ctx.contact_failed=true;contact_fail("mechanic spawn rejected") end
            return
        end
        contact.handle=h
        if not same_contact(contact,ped) then
            contact=nil
            if ctx then ctx.contact_failed=true;contact_fail("spawned ped identity unverified") end
            return
        end
        if ctx~=contact.owner then cleanup_contact(ped);return end
        -- Make only the tracked contact invisible and allow physics to resolve
        -- his real footing. A successful spawn token is NOT proof of landing.
        local a=optional_native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,true)
        local b,v=optional_native(IS_MISSION_ENTITY,"h->b",h)
        local d=optional_native(SET_ENTITY_ALPHA,"h,i32,b->",h,0,false)
        local c=optional_native(CONTACT_VISIBLE,"h,b->",h,true)
        local f=optional_native(CONTACT_FREEZE,"h,b->",h,false)
        if not (a and b and (v==true or v==1) and c and d and f) then
            ctx.contact_failed=true;contact_fail("mechanic setup not verified");cleanup_contact(ped);return
        end
        Leave.begin_ground(contact)
        return -- at least one subsequent game-tick sample before a freeze
    end
    if contact then
        if ctx~=contact.owner then Leave.start(ped)
        elseif contact.placing then Leave.ground_step(contact,ped,ctx,elapsed)
        elseif contact.ready and not same_contact(contact,ped) then
            local exists=live_entity(contact.handle)
            if exists==false and not pending_removal and not ctx.sale_wait
                and (ctx.contact_attempts or 0)<3 then
                contact_log("previous tracked mechanic no longer exists; replacement allowed on next exterior approach")
                contact=nil
            else
                ctx.contact_failed=true
                contact_fail("mechanic no longer available")
                cleanup_contact(ped)
            end
        end
        return
    end
    if not ctx or ctx.contact_failed or ctx.storage_seen or pending_removal then return end
    if dist_sq(x,y,z,ctx.garage.entrance)>CONTACT_SPAWN_RANGE^2 then return end
    -- Probe support before issuing any asynchronous spawn, when available.
    if type(vise.native.resolve)=="function" then
        for _,name in ipairs({SPAWN,RESULT,RELEASE}) do
            local ok,v=pcall(vise.native.resolve,name)
            if not ok or not v or v==0 or v=="0x0000000000000000" then
                ctx.contact_failed=true;contact_fail("tracked spawn API unavailable: "..name);return
            end
        end
    end
    local p,why=contact_position(ctx,ped,x,y,z,in_vehicle)
    if not p then
        if ctx.ground_reason~=why then
            contact_log("waiting for exterior spawn point: "..tostring(why))
            ctx.ground_reason=why
        end
        return
    end
    ctx.ground_reason=nil
    contact_log(string.format("spawn position %.2f, %.2f, %.2f via %s",p[1],p[2],p[3],p[5]))
    local model
    for _,m in ipairs(MECHANIC_MODELS) do
        local ok,v=optional_native(CONTACT_VALID_MODEL,"u64->b",m)
        contact_log("model check "..m.." = "..tostring(ok and v))
        if ok and (v==true or v==1) then model=m;break end
    end
    if not model then ctx.contact_failed=true;contact_fail("no mechanic model validated");return end
    local ok,req=pcall(vise.native.call,SPAWN,"u64,v3,f32->u32",model,p[1],p[2],p[3],p[4])
    if not ok or type(req)~="number" or req<=0 or req%1~=0 then
        ctx.contact_failed=true;contact_fail("tracked mechanic spawn unavailable/refused: "..tostring(req));return
    end
    ctx.contact_attempts=(ctx.contact_attempts or 0)+1
    contact={owner=ctx,req=req,model=model,pos=p}
    contact_error=nil
    contact_log("requested one tracked mechanic at "..garage_label(ctx.garage).." token="..req)
end
local function contact_near(ctx,ped,x,y,z)
    if not contact or not contact.ready or contact.owner~=ctx or not same_contact(contact,ped) then return false end
    local ok,dead=optional_native(CONTACT_DEAD,"h->b",contact.handle)
    if not ok or (dead~=false and dead~=0) then return false end
    local a,mx,my,mz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",contact.handle,true)
    local b,int=optional_native("0xA89B909E4BE89767","h->i32",contact.handle)
    if not a or not b or int~=0 or not exterior_position(ctx.garage,mx,my,mz,false) then return false end
    return (x-mx)^2+(y-my)^2+(z-mz)^2<=CONTACT_TALK_RANGE^2
end
-- Game-owned label ("Staff Member") is archetype metadata. Never edit the
-- game's global text or guess at a name setter. Draw only our tracked ped's
-- own label, in the same white UI used by the Chop Shop.
local function update_contact_label(ped,x,y,z,in_vehicle)
    contact_label=nil
    if not job or not contact or not contact.ready or contact.owner~=job then return end
    local a,pi=optional_native("0xA89B909E4BE89767","h->i32",ped)
    if not a or pi~=0 or not same_contact(contact,ped) then return end
    local alive,dead=optional_native(CONTACT_DEAD,"h->b",contact.handle)
    if not alive or (dead~=false and dead~=0) then return end
    local ok,mx,my,mz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",contact.handle,true)
    if not ok or not finite_number(mx) or not finite_number(my) or not finite_number(mz)
        or (mx-x)^2+(my-y)^2+(mz-z)^2>25^2 then return end
    local sx,sy=buffer.create(8),buffer.create(8)
    local q,visible=optional_native(CONTACT_SCREEN,"v3,buf,buf->b",mx,my,mz+1.35,sx,sy)
    if not q or (visible~=true and visible~=1) then return end
    local a,hx=pcall(buffer.readf32,sx,0)
    local b,hy=pcall(buffer.readf32,sy,0)
    if a and b and finite_number(hx) and finite_number(hy)
        and hx>=0.08 and hx<=0.92 and hy>=0.09 and hy<=0.92 then
        contact_label={x=hx*1920,y=hy*1080}
    end
end

-- Prefer the game's real social target; if it reports a different ped,
-- never allow the proximity fallback. A false/unsupported result is not
-- assumed to mean the player is focusing on our NPC.
local function talk_target()
    if not contact or not contact.ready then return "none" end
    local b=buffer.create(16)
    local ok,focused=optional_native(CONTACT_FOCUS,"i32,buf,b,b->b",0,b,false,false)
    if ok and (focused==true or focused==1) then
        local h=buffer.tostring(b):sub(1,16)
        if h==contact.handle then return "exact" end
        if handle_ok(h) then return "other" end
    end
    return "none"
end
local function facing_mechanic(ped,x,y,z)
    -- A fallback is permitted only when the player is holstered, facing our
    -- exact verified mechanic, and explicitly holds the new sale chord.
    local a,holstered=optional_native(CONTACT_HOLSTERED,"h->b",ped)
    if not a or (holstered~=true and holstered~=1) then return false end
    local b,fx,fy=optional_native(CONTACT_FORWARD,"h->v3",ped)
    local c,mx,my,mz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",contact.handle,true)
    if not b or not c or not finite_number(fx) or not finite_number(fy)
        or not finite_number(mx) or not finite_number(my) or not finite_number(mz) then return false end
    local dx,dy=mx-x,my-y
    local d=math.sqrt(dx*dx+dy*dy)
    local f=math.sqrt(fx*fx+fy*fy)
    return d>=0.25 and d<=CONTACT_TALK_RANGE and f>0.1 and (dx*fx+dy*fy)/(d*f)>=0.5
end
local function clear_fallback()
    fallback_active=false;fallback_held=0
end
-- Triangle also enters vehicles, so only accept it close to and facing him.
local function close_to_mechanic(ped,x,y,z)
    local c,mx,my=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",contact.handle,true)
    if not c or not finite_number(mx) or not finite_number(my) then return false end
    local dx,dy=mx-x,my-y
    local d=math.sqrt(dx*dx+dy*dy)
    if d>CONTACT_TALK_RANGE then return false end
    local b,fx,fy=optional_native(CONTACT_FORWARD,"h->v3",ped)
    if not b or not finite_number(fx) or not finite_number(fy) then return true end
    local f=math.sqrt(fx*fx+fy*fy)
    return d<0.25 or f<=0.1 or (dx*fx+dy*fy)/(d*f)>=0.5
end
-- A distinct interaction prompt is not a timed notification. Its lifetime
-- is tied to the exact mechanic and the existing sell eligibility checks.
-- Native registration uses VISE's documented standalone Triangle definition.
-- Change native_enabled to false to use only the projected HUD badge.
Extra.sale_prompt = {
    native_enabled = true,
    id = nil, owner = nil, handle = nil, eligible = false,
    anchor = nil, active = false, failed = false, confirmed = false,
    poll = 0, misses = 0, retire = false, retry = 0, attempts = 0,
    register = "PLAYER::_REGISTER_STANDALONE_INTERACTION",
    words = "VISE::_SET_INTERACTION_PROMPT_TEXT",
    grant = "PLAYER::_GRANT_INTERACTION",
    exists = "PLAYER::IS_PLAYER_CONTROL_ON",
    unregister = "PLAYER::_UNREGISTER_STANDALONE_INTERACTION",
}
function Extra.prompt_log(s)
    vise.log("chop_job PROMPT: " .. s)
end

-- Remove only the prompt ID created by this script. Never mutate the
-- game's Staff Member or other built-in interactions.
function Extra.remove_sale_prompt(dt)
    local p = Extra.sale_prompt
    p.confirmed, p.retire = false, true
    if not p.id then p.retire = false; return true end
    p.retry = math.max(0, p.retry - (dt or 0))
    if p.retry > 0 then return false end
    local ok, reason = pcall(vise.native.call, p.unregister, "i32->", p.id)
    if ok then
        Extra.prompt_log("removed interaction " .. p.id)
        p.id, p.retire, p.retry, p.attempts = nil, false, 0, 0
        return true
    end
    p.attempts = p.attempts + 1
    if p.attempts == 1 then Extra.prompt_log("unregister refused: " .. tostring(reason)) end
    -- Retain the ID and do not allocate a duplicate if cleanup fails.
    p.retry = math.min(5, 0.5 * p.attempts)
    return false
end

function Extra.offer_sale_prompt(ctx)
    local p = Extra.sale_prompt
    p.eligible, p.next_owner, p.next_handle = true, ctx, contact.handle
    -- Project a point near the mechanic's torso using the same native that
    -- already draws MECHANIC above his head. No game calls in HUD rendering.
    local a,mx,my,mz = optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",contact.handle,true)
    if not a or not finite_number(mx) or not finite_number(my) or not finite_number(mz) then return end
    local sx,sy = buffer.create(8),buffer.create(8)
    local ok,visible = optional_native(CONTACT_SCREEN,"v3,buf,buf->b",mx,my,mz+0.20,sx,sy)
    if not ok or (visible~=true and visible~=1) then return end
    local rx,hx = pcall(buffer.readf32,sx,0)
    local ry,hy = pcall(buffer.readf32,sy,0)
    if rx and ry and finite_number(hx) and finite_number(hy)
        and hx>=0.04 and hx<=0.96 and hy>=0.08 and hy<=0.93 then
        local x = hx*1920+48
        if x+380>1890 then x=hx*1920-428 end
        p.anchor = { x=math.max(24,x), y=math.max(84,math.min(1024,hy*1080-20)) }
    end
end

function Extra.finish_sale_prompt(dt)
    local p = Extra.sale_prompt
    local step = type(dt)=="number" and math.max(0,math.min(dt,0.25)) or 0
    -- An early return (driving away, cancelled job, invalid sale, deletion,
    -- preflight or loading) must remove the interaction immediately.
    local eligible = p.eligible and job and not job.sale_wait and not pending_removal
        and contact and contact.ready and contact.owner==job
        and p.next_owner==job and p.next_handle==contact.handle
    if not eligible then
        p.eligible, p.anchor, p.active, p.failed = false, nil, false, false
        Extra.remove_sale_prompt(step)
        return
    end
    if p.active and (p.owner~=p.next_owner or p.handle~=p.next_handle) then
        p.active, p.failed = false, false
        Extra.remove_sale_prompt(step)
    end
    if not p.active then
        p.active,p.owner,p.handle,p.failed,p.poll,p.misses = true,p.next_owner,p.next_handle,false,0,0
    end
    if p.retire then
        Extra.remove_sale_prompt(step)
        return
    end
    if not p.native_enabled or p.failed then return end
    if not p.id then
        -- All required calls must be present. No speculative raw native.
        if type(vise.native.resolve)~="function" then
            p.failed=true
            Extra.prompt_log("native resolver unavailable; projected prompt enabled")
            return
        end
        for _,name in ipairs({p.register,p.words,p.grant,p.exists,p.unregister}) do
            local ok,resolved=pcall(vise.native.resolve,name)
            if not ok or not resolved or resolved==0 then
                p.failed=true
                Extra.prompt_log(name .. " unavailable; projected prompt enabled")
                return
            end
        end
        -- 0x86466347 = signed i32 -2042207417, Triangle (Y), simple press.
        -- v3 origin follows the target entity; v3 offset anchors the action.
        local ok,id=pcall(vise.native.call,p.register,"i32,v3,h,v3,b,b,i32,b->i32",
            -2042207417,0,0,0,p.handle,0,0,0.20,true,false,0,false)
        if not ok or type(id)~="number" or id%1~=0 or id==0 or id==-1 then
            p.failed=true
            Extra.prompt_log("registration refused; projected prompt enabled: " .. tostring(id))
            return
        end
        p.id,p.poll,p.misses,p.confirmed=id,0,0,false
        local label=buffer.fromstring("CHOP UP STOLEN VEHICLE\0")
        local text_ok,text_error=pcall(vise.native.call,p.words,"i32,buf->",id,label)
        local grant_ok,grant_error=false,nil
        if text_ok then grant_ok,grant_error=pcall(vise.native.call,p.grant,"i32->",id) end
        if not text_ok or not grant_ok then
            p.failed=true
            Extra.prompt_log("text/grant refused; projected prompt enabled: " .. tostring(text_ok and grant_error or text_error))
            Extra.remove_sale_prompt()
            return
        end
        Extra.prompt_log("registered Triangle interaction " .. id .. " on verified mechanic")
        return
    end
    -- Registration is not proof of display. Poll the game for the prompt ID,
    -- and keep the projected badge if the native does not retain it.
    p.poll=p.poll+step
    if p.poll<0.25 then return end
    p.poll=0
    local ok,found=pcall(vise.native.call,p.exists,"i32->b",p.id)
    if ok and (found==true or found==1) then
        if not p.confirmed then Extra.prompt_log("native interaction exists; display needs console verification") end
        p.confirmed,p.misses=true,0
    else
        p.confirmed,p.misses=false,p.misses+1
        if p.misses>=3 then
            p.failed=true
            Extra.prompt_log("native interaction not retained; projected prompt enabled")
            Extra.remove_sale_prompt()
        end
    end
end

-- The fallback uses an actual drawn Triangle symbol, not a font-dependent
-- Unicode glyph. It is distinct from the normal timed top-right notices.
function Extra.draw_sale_prompt()
    local p=Extra.sale_prompt
    if not p.eligible or p.confirmed or (p.native_enabled and not p.failed) or not p.anchor then return end
    local x,y=p.anchor.x,p.anchor.y
    vise.ui.draw_rect(x,y,380,40,0.02,0.025,0.035,0.80,5)
    local cx,top=x+20,y+10
    for i=0,8 do
        local dx=i*1.10
        vise.ui.draw_rect(cx-dx-1.25,top+i*2,2.5,2.6,1,1,1,1,0)
        vise.ui.draw_rect(cx+dx-1.25,top+i*2,2.5,2.6,1,1,1,1,0)
    end
    vise.ui.draw_rect(cx-10,top+17,20,2.5,1,1,1,1,0)
    local pushed=chop_font and vise.ui.push_font(chop_font)
    vise.ui.draw_text(x+37,y+5,"CHOP UP STOLEN VEHICLE",1,1,1,1)
    if pushed then vise.ui.pop_font() end
end

local function talk_input(ctx,ped,x,y,z,dt,valid,why)
    local tri=vise.input.pad_is_down("Y") -- PS5 Triangle / XInput Y
    local down=tri==true or tri==1
    local pressed=down and not talk_latched
    talk_latched=down
    contact_detail=nil -- keep technical exterior status out of the player HUD
    if not contact_near(ctx,ped,x,y,z) then
        clear_fallback()
        if ctx.contact_failed then contact_hint="Mechanic unavailable. Check the log."
        elseif not contact or not contact.ready then contact_hint="Waiting for mechanic. Remain outside."
        else
            contact_hint="Let's get this chopped."
            contact_detail="Speak to your mechanic."
        end
        return false
    end
    -- The contact prompt is independent of a stale in-car sample. It may
    -- authorize a sale only if the current exact vehicle passes sale_context.
    if not valid then
        clear_fallback()
        contact_hint="Mechanic | Sale not ready"
        if ctx.storage_seen then contact_detail="Storage detected. Use a fresh vehicle."
        elseif why=="vehicle too close to garage door" then
            contact_detail="Move the vehicle at least 5m clear of the garage door."
        elseif why=="vehicle outside garage radius" or why=="vehicle too far from recorded mechanic" then
            contact_detail="Bring the vehicle closer to the mechanic."
        elseif why=="vehicle wrong elevation" then
            contact_detail="Park on the mechanic's street level."
        elseif why=="vehicle outside garage front approach" then
            contact_detail="Park outside, clear of the garage entrance."
        elseif why=="player or car not verified exterior" then
            contact_detail="The vehicle must remain outside the garage."
        elseif why=="player not close to target" then
            contact_detail="Park the vehicle closer to the mechanic."
        elseif why=="vehicle unavailable or occupied" then
            contact_detail="Leave the delivery vehicle empty nearby."
        else contact_detail="Handoff blocked. Check vehicle and log." end
        if ctx.talk_block~=why then
            ctx.talk_block=why;contact_log("sale not ready: "..tostring(why))
        end
        return false
    end
    ctx.talk_block=nil
    if not close_to_mechanic(ped,x,y,z) then
        contact_hint="Let's get this chopped."
        contact_detail="Step up and face the mechanic."
        return false
    end
    contact_l2=true -- show the sell prompt ahead of older messages
    contact_hint="TRIANGLE  |  Chop up stolen vehicle"
    Extra.offer_sale_prompt(ctx)
    if pressed then contact_log("sale requested by Triangle (verified nearby mechanic)") end
    return pressed
end

local function sale_context(ctx,ped,in_vehicle,require_car)
    if in_vehicle or ped~=ctx.record_ped
        or inventory_id(garage_native(GET_PED_INVENTORY,"h->i32",ped))~=ctx.record_inv then
        return false,"character or on-foot context changed"
    end
    local own=owns_garage(ped,ctx.garage)
    if not own then return false,"garage ownership no longer verified" end
    local ok,x,y,z=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",ped,true)
    local a,pi=optional_native("0xA89B909E4BE89767","h->i32",ped)
    if not ok or not a or pi~=0 or not exterior_position(ctx.garage,x,y,z,false) then
        return false,"player left exterior hand-off"
    end
    if not contact_near(ctx.contact_ctx or ctx,ped,x,y,z) then
        return false,"mechanic no longer available or within interaction range"
    end
    if require_car then
        if live_entity(ctx.car)~=true or not empty_vehicle(ctx.car) then
            return false,"vehicle unavailable or occupied"
        end
        local v,vx,vy,vz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",ctx.car,true)
        if not v then return false,"vehicle position unavailable" end
        return verified_handoff(ctx,ped,ctx.car,x,y,z,vx,vy,vz)
    end
    return true
end
-- Before payment, sale_context requires the owned garage, the player,
-- the exact mechanic and the exact vehicle to be together. Once payment
-- is committed, the deal is settled. Disposal is an independent operation:
-- do NOT require the player to keep facing / standing near the mechanic.
-- Keep all the safeguards that prevent deleting an occupied, stored,
-- linked, or unrelated car.
local function paid_vehicle_context(r)
    if not r or not r.contact_ctx or r.car~=r.contact_ctx.car or not sold[r.car]
        or not handle_ok(r.car) or r.cash+r.bank~=r.pay then
        return false,"exact fully paid vehicle not verified"
    end
    if r.contact_ctx.storage_seen then return false,"sold car previously entered storage" end
    if live_entity(r.car)~=true then return false,"paid vehicle no longer exists or is unverified" end
    if not empty_vehicle(r.car) then return false,"paid vehicle occupied or seats unverified" end
    local a,vi=optional_native("0xA89B909E4BE89767","h->i32",r.car)
    if not a or vi~=0 then return false,"paid vehicle is not verified exterior" end
    local link=read_link(r.car)
    if link~="none" then return false,"paid vehicle inventory link "..tostring(link) end
    local b,vx,vy,vz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",r.car,true)
    if not b or not exterior_position(r.garage,vx,vy,vz,true) then
        return false,"paid vehicle no longer parked outside the garage entrance"
    end
    -- A real negative mission-state read is not ignored. If this optional
    -- read is unsupported, the earlier successful claim remains required.
    local m,mission=optional_native(IS_MISSION_ENTITY,"h->b",r.car)
    if (m and mission~=true and mission~=1) or not r.claim_confirmed then
        return false,"paid mission vehicle claim no longer verified"
    end
    return true
end
-- The current observation is a temporary outdoor respawn, which stops
-- after another car is driven. The original entity was confirmed gone.
-- Address the documented last-driven / player-considered flags BEFORE
-- world deletion; never edit a garage inventory or delete another model
-- because it looks similar. All commands run only AFTER full payment.
-- Native names/signatures are from the supplied ViceHook SDK and hashes
-- present in both supplied PS5 native maps.
local TRACK_LAST_A="0xF4F4E615D069188D" -- GET_PLAYERS_LAST_VEHICLE
local TRACK_LAST_B="0x4696A1E656B0C1F5" -- VI_GET_PLAYERS_LAST_VEHICLE_B
local TRACK_RESET_PED="0x9572274444721730" -- RESET_PED_LAST_VEHICLE
local TRACK_CONSIDERED="0x93A7DA1AAB7FF2C7" -- SET_VEHICLE_IS_CONSIDERED_BY_PLAYER
local TRACK_OWNED="0x12C6863A44A5C057" -- SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER
local TRACK_NEAREST="0xC9BAE7E4AD0BA2FC" -- GET_CLOSEST_VEHICLE
local sold_watch=nil
local function last_ref(hash,car)
    local ok,h=optional_native(hash,"->h")
    if not ok then return "unavailable" end
    if h==nil or h==ZERO_GUID or h==0 then return "none" end
    if not handle_ok(h) then return "unavailable" end
    if h==car then return "sold" end
    return "other"
end
local function log_last_refs(r,where)
    local a,b=last_ref(TRACK_LAST_A,r.car),last_ref(TRACK_LAST_B,r.car)
    record_log("TRACKING "..where..": lastA="..a.." lastB="..b)
    return a,b
end
local function reset_sold_last_ref(r,where)
    local a,b=log_last_refs(r,where.." before reset")
    if a=="other" or b=="other" or a=="unavailable" or b=="unavailable"
        or (a~="sold" and b~="sold") then
        record_log("TRACKING reset skipped: no unambiguous sold last vehicle")
        return
    end
    local ok,ped=optional_native("PLAYER::PLAYER_PED_ID","->h")
    if not ok or not ped or ped~=r.record_ped
        or inventory_id(garage_native(GET_PED_INVENTORY,"h->i32",ped))~=r.record_inv then
        record_log("TRACKING reset skipped: original character/inventory no longer active")
        return
    end
    local iv,in_car=optional_native("PED::IS_PED_IN_ANY_VEHICLE","h,b->b",ped,false)
    if not iv or (in_car~=false and in_car~=0) then
        record_log("TRACKING reset skipped: player not verified on foot")
        return
    end
    -- Both last-vehicle reads agreed that no different vehicle is being
    -- tracked, at least one names the exact paid handle, and the original
    -- character is on foot. Never clear an unrelated player's last vehicle.
    local dispatched=optional_native(TRACK_RESET_PED,"h->",ped)
    record_log("TRACKING RESET_PED_LAST_VEHICLE dispatched="..tostring(dispatched))
    log_last_refs(r,where.." after reset")
end
local function snapshot_sold_vehicle(r)
    local ok,x,y,z=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",r.car,true)
    if ok and finite_number(x) and finite_number(y) and finite_number(z) then
        r.sale_pos={x,y,z}
    end
    local m,model=optional_native(CONTACT_MODEL,"h->u64",r.car)
    if m and type(model)=="string" then r.sale_model=model end
end
local function clear_sold_flags(r)
    -- These are live entity flags, NOT ownership/garage inventory mutations.
    -- Do not use SET_VEHICLE_AS_NO_LONGER_NEEDED: that would release the
    -- mission claim required for the checked delete and might break fade.
    local considered=optional_native(TRACK_CONSIDERED,"h,b->",r.car,false)
    local owned=optional_native(TRACK_OWNED,"h,b->",r.car,false)
    record_log("TRACKING sold-vehicle flags dispatched: considered="..tostring(considered)
        .." owned="..tostring(owned))
end
local function start_sold_watch(r)
    if not r.sale_pos or not r.sale_model then return end
    -- Watch only the last completed sale for 3 minutes. This is diagnostic,
    -- never a deletion target. Same model/position does NOT prove identity.
    sold_watch={car=r.car,ped=r.record_ped,pos=r.sale_pos,model=r.sale_model,
        age=0,elapsed=0,state=nil}
    record_log("TRACKING read-only post-sale watch armed (180s); model="..r.sale_model)
end
local function update_sold_watch(dt,ped,x,y,z)
    local w=sold_watch
    if not w then return end
    dt=math.min(math.max(dt,0),0.25)
    w.age=w.age+dt;w.elapsed=w.elapsed+dt
    if w.age>=180 or ped~=w.ped then sold_watch=nil;return end
    if w.elapsed<1 then return end
    w.elapsed=0
    if dist_sq(x,y,z,w.pos)>120^2 then
        if w.state~="away" then record_log("TRACKING watch: left sale area");w.state="away" end
        return
    end
    local a,b=last_ref(TRACK_LAST_A,w.car),last_ref(TRACK_LAST_B,w.car)
    local original=live_entity(w.car)
    -- SDK GET_CLOSEST_VEHICLE, radius and flags 70 from the supplied
    -- Kerosene's working game.cpp query. No filter, then independently check
    -- model and distance. Never treat a matching model as a unique identity.
    local ok,h=optional_native(TRACK_NEAREST,"v3,f32,u64,i32->h",w.pos[1],w.pos[2],w.pos[3],3.5,"0x0000000000000000",70)
    local match=false
    if ok and handle_ok(h) and h~=w.car and live_entity(h)==true then
        local m,model=optional_native(CONTACT_MODEL,"h->u64",h)
        local c,vx,vy,vz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
        match=m and model_equal(model,w.model) and c and finite_number(vx) and finite_number(vy)
            and finite_number(vz) and dist_sq(vx,vy,vz,w.pos)<=3.5^2
    end
    local state="original="..tostring(original).." same_model_new_handle="..tostring(match).." closest_query="..(ok and "ok" or "unavailable").." lastA="..a.." lastB="..b
    if w.state~=state then
        w.state=state
        record_log("TRACKING watch: "..state.."; observation only")
    end
end
local function review_sale(r,why)
    sale_review_required=true
    if live_entity(r.car)==true then restore_opacity(r) end
    pending_removal=nil; garage_hint=nil; garage_check_elapsed=CHECK_INTERVAL
    record_log("REVIEW: "..tostring(why).."; paid="..r.pay.."; further sales blocked for session")
    say("Transaction requires review.",10,"Payment secured. Check the vehicle and log.")
end
local function begin_removal(ctx)
    local car=ctx.car
    sold[car]=true
    local r={car=car,pay=ctx.pay_total,cash=ctx.wallet_paid,bank=ctx.bank_paid,
        damage=ctx.damage_assessment,garage=ctx.garage,record_inv=ctx.record_inv,record_ped=ctx.record_ped,contact_ctx=ctx,
        elapsed=0,update_elapsed=0,original_alpha=255,last_alpha=255,
        phase="fade",poll=0,stage_time=0,absent_reads=0}
    pending_removal=r
    choose_removal_clock(r)
    local claimed,err,confirmed=claim_paid_vehicle(r)
    if not claimed or not confirmed then return review_sale(r,"mission claim not confirmed: "..tostring(err)) end
    r.claim_confirmed=true
    local safe,why=paid_vehicle_context(r)
    if not safe then return review_sale(r,why) end
    snapshot_sold_vehicle(r)
    reset_sold_last_ref(r,"after payment")
    local tracking_safe,tracking_why=paid_vehicle_context(r)
    if not tracking_safe then return review_sale(r,tracking_why) end
    record_log("paid disposal detached from player/mechanic range; exact exterior vehicle checks remain active")
    record_log("full payment $"..r.pay.."; confirmed unlinked exterior vehicle; starting "..VEHICLE_FADE_SECONDS.."s fade")
    say("Payment secured. Preparing sale.",8,receipt_line(r))
end
local function step_preflight(dt,ped,in_vehicle)
    local ctx=job
    local w=ctx and ctx.sale_wait
    if not w then return end
    local valid,why=sale_context(ctx,ped,in_vehicle,true)
    if not valid then
        ctx.sale_wait=nil; reset_handoff_sample()
        say(ctx.storage_seen and HANDOFF_STORED or "Handoff interrupted.",8,
            ctx.storage_seen and HANDOFF_STORED_LINE or "Park outside, re-enter and exit.")
        record_log("preflight refused: "..tostring(why))
        return
    end
    -- Wait for the empty vehicle to have no inventory link over several
    -- separated samples, allowing the game's exit-to-storage transition time.
    w.poll=w.poll+math.min(math.max(dt,0),0.25)
    if w.poll<0.25 then return end
    w.poll=0;w.good=w.good+1
    if w.good<3 then return end
    record_log("preflight confirmed unlinked exterior vehicle (3 samples)")
    finalize_condition_price()
    if not settle_job() then ctx.sale_wait=nil; reset_handoff_sample();return end
    clear_return_waypoint()
    job=nil;garage_hint=nil;garage_check_elapsed=CHECK_INTERVAL
    begin_removal(ctx)
end
local function update_removal(dt)
    local r=pending_removal
    if not r then return end
    dt=removal_delta(r,dt)
    local live=live_entity(r.car)
    if live==nil then return review_sale(r,"entity existence unavailable") end
    if r.phase=="fade" then
        if not live then
            -- An external despawn is not the same as a successful scripted
            -- delete. Allow a short confirmation window and never address
            -- a different entity. If the original becomes valid again,
            -- the same paid fade can continue after fresh safety checks.
            r.phase="verify_early";r.stage_time=0;r.poll=0;r.absent_reads=0
            record_log("paid vehicle disappeared before delete; checking exact original")
            return
        end
        local valid,why=paid_vehicle_context(r)
        if not valid then return review_sale(r,why) end
        if not r.initialized then
            local ok,a=optional_native(GET_ENTITY_ALPHA,"h->i32",r.car)
            if not ok or type(a)~="number" or a<1 or a>255 or a%1~=0 then
                return review_sale(r,"starting opacity unavailable")
            end
            r.original_alpha,r.last_alpha,r.initialized=a,a,true
        end
        r.elapsed=r.elapsed+dt;r.update_elapsed=r.update_elapsed+dt
        local progress=math.min(1,r.elapsed/VEHICLE_FADE_SECONDS)
        if r.update_elapsed>=FADE_UPDATE_INTERVAL or progress>=1 then
            r.update_elapsed=0
            local a=math.floor(r.original_alpha*(1-progress)+0.5)
            if a~=r.last_alpha then
                local ok=optional_native(SET_ENTITY_ALPHA,"h,i32,b->",r.car,a,false)
                if not ok then return review_sale(r,"fade API unavailable") end
                r.last_alpha,r.alpha_changed=a,true
            end
        end
        if progress<1 then return end
        local ok,a=optional_native(GET_ENTITY_ALPHA,"h->i32",r.car)
        if not ok or a~=0 then return review_sale(r,"fade completion not verified") end
        -- Last possible safety check: no link, no indoors, no occupants.
        local safe,reason=paid_vehicle_context(r)
        if not safe then return review_sale(r,reason) end
        snapshot_sold_vehicle(r)
        -- Give the engine the full fade interval to drop its recent-car
        -- association; recheck just before deletion in case it was retained.
        reset_sold_last_ref(r,"before delete")
        clear_sold_flags(r)
        log_last_refs(r,"after clearing flags")
        safe,reason=paid_vehicle_context(r)
        if not safe then return review_sale(r,reason) end
        local dispatched,err=pcall(function() vise.native.call(DELETE_VEHICLE,"buf->",buffer.fromstring(r.car)) end)
        record_log("DELETE_VEHICLE dispatched="..tostring(dispatched).." after outdoor fade; no inventory removal or relocation")
        if not dispatched then return review_sale(r,"world deletion failed: "..tostring(err)) end
        r.phase="verify_world";r.stage_time=0;r.poll=0
        say("Payment secured. Finalising sale.",8,receipt_line(r))
        return
    end
    if r.phase=="verify_early" and live then
        local safe,why=paid_vehicle_context(r)
        if not safe then return review_sale(r,why) end
        r.phase="fade";r.stage_time=0;r.poll=0;r.absent_reads=0
        record_log("exact paid vehicle reappeared; continuing checked fade")
        return
    end
    -- Once the delete native was dispatched, verify the original GUID only.
    -- The absence poll must not depend on either actor or access an absent car.
    r.stage_time=r.stage_time+dt;r.poll=r.poll+dt
    if r.poll<0.25 then return end
    r.poll=0
    if live then r.absent_reads=0 else r.absent_reads=r.absent_reads+1 end
    -- Never delete a replacement handle. Identify only the original.
    if not live and r.absent_reads>=2 and r.stage_time>=1.0 then
        if r.phase=="verify_early" then
            finish_removal(false,"original paid vehicle absent before deletion; scripted removal not verified",true)
        else
            record_log("SALE VERIFIED: original unlinked exterior vehicle gone; no parking record was observed")
            log_last_refs(r,"after delete")
            start_sold_watch(r)
            finish_removal(true,"original exterior vehicle removed; persistence across reload not tested")
        end
    elseif r.stage_time>=2.5 then return review_sale(r,"original vehicle removal not confirmed") end
end

local function distance(x, y, z)
    local dx, dy, dz = x - job.x, y - job.y, z - job.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function Extra.update(dt, x, y, z)
    local step = math.min(dt, 0.25)
    Extra.reap()
    prompt.age = prompt.age + step
    -- The game refused the colour on the creation tick; retry for a few seconds.
    local c = Extra.recolour
    if c and c.blip ~= Extra.blip then
        Extra.recolour = nil
    elseif c then
        c.age, c.wait = c.age + step, c.wait + step
        if c.wait >= 0.25 then
            c.wait, c.tries = 0, c.tries + 1
            local ok, result = optional_native(Extra.COLOUR, "i32,b,i32->b", c.blip, true, Extra.PINK)
            local done = ok and (result == true or result == 1)
            if done or not ok or c.age >= 5 then
                Extra.recolour = nil
                vise.log("chop_job GPS: colour " .. (done and "accepted" or "refused") .. " after " .. c.tries .. " retries")
            end
        end
    end
    -- Confirm the pink destination took; otherwise restore the normal waypoint.
    local v = Extra.verify
    if v and v.job == job then
        v.age = v.age + step
        if v.age >= 1.0 then
            Extra.verify = nil
            local ok, active = optional_native(WAYPOINT_ACTIVE, "->b")
            if not ok or not (active == true or active == 1) then
                Extra.drop_blip()
                optional_native(SET_WAYPOINT, "f32,f32,f32,i32->", job.drop[1], job.drop[2], job.drop[3], 0)
                vise.log("chop_job GPS: pink destination not confirmed; normal waypoint used")
            end
        end
    end
    -- Garage prompt timer. It only runs while the prompt can actually be seen.
    if job then
        Extra.hint_text, Extra.hint_age = nil, 0
    elseif garage_hint then
        if garage_hint ~= Extra.hint_text then
            Extra.hint_text, Extra.hint_age = garage_hint, 0
        elseif message_left <= 0 or (message == STARTUP_MESSAGE and message_left <= 6) then
            Extra.hint_age = Extra.hint_age + step
        end
    elseif Extra.hint_text and Extra.hint_garage then
        local g = Extra.hint_garage
        if math.min(dist_sq(x, y, z, g.entrance), dist_sq(x, y, z, g.room)) > Extra.REARM ^ 2 then
            Extra.hint_text, Extra.hint_age = nil, 0
        end
    end
end

-- Prompt each time the player leaves the stolen vehicle away from the garage.
function Extra.exit_check(ped, in_vehicle, x, y, z)
    if not job.car then return end
    local current = nil
    if in_vehicle then
        current = call("PED::GET_VEHICLE_PED_IS_USING", "h->h", ped)
        if not current then return end
    end
    if current == job.car then
        job.was_in_car = true
        if message == Extra.EXIT or message == Extra.EXIT_BIKE then message_left = 0 end
    elseif job.was_in_car then
        job.was_in_car = false
        if not near_job_garage(x, y, z) then
            say(job.vehicle_class == "Motorcycle" and Extra.EXIT_BIKE or Extra.EXIT,
                Extra.SHOW + Extra.FADE, Extra.EXIT_LINE)
        end
    end
end

function Extra.alpha(display, extra)
    local age
    if not job and display == garage_hint and display == Extra.hint_text then
        age = Extra.hint_age
    else
        local key = display .. "|" .. (extra or "")
        if key ~= prompt.key then prompt.key, prompt.age = key, 0 end
        age = prompt.age
    end
    return math.max(0, math.min(1, (Extra.SHOW + Extra.FADE - age) / Extra.FADE))
end

function Extra.game_tick(dt)
    dt = type(dt) == "number" and math.max(0, dt) or 0
    if startup_ready then message_left = message_left - dt end
    contact_label=nil

    local ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ped then
        garage_hint = nil
        startup_valid_time, startup_cam_time = 0, 0
        reset_handoff_sample()
        read_hold_toggle(dt, false)
        return
    end

    local in_car = call("PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", ped, false)
    local x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
    if in_car == nil or not x or not y or not z then
        garage_hint = nil
        startup_valid_time, startup_cam_time = 0, 0
        reset_handoff_sample()
        read_hold_toggle(dt, false)
        return
    end
    local in_vehicle = in_car == true or in_car == 1
    if not update_startup(dt) then
        read_hold_toggle(dt, false)
        return
    end

    Extra.update(dt,x,y,z)
    update_sold_watch(dt,ped,x,y,z)
    contact_tick(dt,ped,x,y,z,in_vehicle)
    update_contact_label(ped,x,y,z,in_vehicle)
    contact_hint=nil
    contact_detail=nil
    contact_l2=false
    if in_vehicle or not job or not job.parked_exterior then reset_talk() end

    -- A settled sale owns this phase until deletion is verified or abandoned.
    -- Holding the control cannot start another job or re-run payment here.
    if pending_removal then
        read_hold_toggle(dt, false)
        update_removal(dt)
        return
    end

    if job and job.sale_wait then
        read_hold_toggle(dt,false)
        step_preflight(dt,ped,in_vehicle)
        return
    end

    -- Left D-pad is also used by the game's in-vehicle controls; only act on foot.
    local toggle = read_hold_toggle(dt, (not in_vehicle or job ~= nil) and not vise.input.pad_is_down("LT"))
    debug_elapsed = debug_elapsed + dt

    -- Cache HUD state on the game tick, not in the render callback.
    -- Recheck immediately on the activation press, never trust a stale HUD hint.
    if not job then
        garage_check_elapsed = garage_check_elapsed + dt
        if toggle or garage_check_elapsed >= CHECK_INTERVAL then
            garage_check_elapsed = 0
            local garage, inside, detail = garage_status(ped, x, y, z)
            update_garage_hint(garage, inside, in_vehicle, detail)

            if toggle then
                if sale_review_required then
                    say("Transaction requires review.",8,"Check the garage and log before restarting.")
                    return
                end
                if garage and inside and not in_vehicle then
                    job = { x = x, y = y, z = z, garage = garage, car = nil, drop = exterior_waypoint(garage),
                        handoff_verified = false, handoff_elapsed = 0 }
                    garage_hint = nil
                    debug_once = false
                    debug_elapsed = 0
                    vise.log("chop_job GARAGE: activated at " .. garage_label(garage))
                    -- Custom WAV beside this script; needs a loader with vise.audio.
                    local audio = vise.audio
                    local played = audio and audio.play and select(2, pcall(audio.play, "chop_job_start.wav"))
                    vise.log("chop_job SOUND: start sound played=" .. tostring(played or false))
                    say("Source a vehicle from another neighbourhood.", 10,
                        "Bring it back to your mechanic.")
                elseif garage then
                    -- The continuous contextual prompt already explains the restriction.
                    vise.log("chop_job GARAGE: activation blocked at " .. garage_label(garage))
                end
                -- Away from an owned garage: do nothing, show no start prompt.
                return
            end
        end
        if not job then return end
    end

    if toggle then
        if paid_total() > 0 or job.payment_uncertain then
            say("Payment is still pending.", 6, "Finish this hand-off first.")
            return
        end
        clear_return_waypoint()
        job = nil
        garage_hint = nil
        garage_check_elapsed = CHECK_INTERVAL
        say("Job ditched.", 6, "No car, no cash, no questions.")
        return
    end

    Extra.exit_check(ped,in_vehicle,x,y,z)

    if in_vehicle then
        job.parked_exterior=false
        if not debug_once or debug_elapsed >= 3 then
            debug_once = true
            debug_elapsed = 0
            vise.log("chop_job DEBUG: in_vehicle=" .. tostring(in_car) .. ", player_distance=" .. tostring(distance(x, y, z)))
        end

        local car = call("PED::GET_VEHICLE_PED_IS_USING", "h->h", ped)
        if not car then
            vise.log("chop_job DEBUG: GET_VEHICLE_PED_IS_USING returned nil")
            reset_handoff_sample()
            return
        end

        local pickup_distance = distance(x, y, z)
        if not job.car and not sold[car] and pickup_distance >= MIN_AWAY and finite_number(pickup_distance) then
            local status=read_link(car)
            local inv=inventory_id(garage_native(GET_PED_INVENTORY,"h->i32",ped))
            if status~="none" or not inv then
                if job.rejected_car~=car then
                    job.rejected_car=car
                    record_log("pickup refused: link="..tostring(status))
                    say("Find an unregistered vehicle.",6,"Existing ownership or inventory link not clear.")
                end
                return
            end
            job.record_inv,job.record_ped=inv,ped
            job.car = car
            record_log("pickup accepted: no inventory link; inv="..tostring(inv))
            quote_vehicle(car, pickup_distance)
            set_return_waypoint()
            say(Extra.pickup_prompt(), 10,
                string.format("%s | %.2f km | $%d", job.vehicle_class, job.pickup_distance / 1000, job.pay_total))
        end

        -- Detect an indoor delivery or any persistence link BEFORE the exit.
        if job.car == car and near_job_garage(x, y, z) then
            local vx,vy,vz=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",car,true)
            local verified,detail=verified_handoff(job,ped,car,x,y,z,vx,vy,vz)
            job.handoff_verified=verified
            job.handoff_elapsed=job.handoff_elapsed+dt
            if verified and (job.inside~=car or not job.damage_preview or job.handoff_elapsed>=HANDOFF_CHECK_INTERVAL) then
                job.handoff_elapsed=0
                job.damage_preview=condition_price_locked() and job.damage_assessment or assess_damage(car)
            elseif not verified then job.damage_preview=nil end
            set_handoff_state(verified and "ready" or (job.storage_seen and "stored" or "outside"),detail)
            if verified and message==HANDOFF_READY then message_line2=payout_line() end
        else
            job.handoff_verified=false
            job.handoff_elapsed=0
            set_handoff_state(nil,nil)
        end

        job.inside = car
    else
        if job.car and job.inside == job.car then
            vise.log("chop_job DEBUG: exited vehicle; player_distance=" .. tostring(distance(x, y, z)))
        end

        -- An exact exit near the active garage arms the interaction, even if
        -- the last driving-frame sample was stale or failed. It does NOT
        -- authorize money or removal. Every on-foot attempt rechecks current
        -- ownership, no interior, distance, no inventory link, empty vehicle
        -- and the tracked mechanic; preflight repeats those checks three times.
        if job.car and job.inside==job.car and near_job_garage(x,y,z) then
            job.parked_exterior=true
            reset_talk()
            local exists=live_entity(job.car)
            local ok,vx,vy,vz
            if exists==true then ok,vx,vy,vz=optional_native("ENTITY::GET_ENTITY_COORDS","h,b->v3",job.car,true) end
            local verified,why=false,"vehicle position unavailable"
            if exists==true and ok then
                verified,why=verified_handoff(job,ped,job.car,x,y,z,vx,vy,vz)
            end
            if verified then
                say("Merchandise delivered.",6,"Time to get it chopped.")
                record_log("parked outside; awaiting mechanic interaction")
            else
                say(job.storage_seen and HANDOFF_STORED or HANDOFF_OUTSIDE,6,
                    job.storage_seen and HANDOFF_STORED_LINE or HANDOFF_OUTSIDE_LINE)
                record_log("exit sample not eligible: "..tostring(why).."; current position will be rechecked at mechanic")
                if ok and finite_number(vx) and finite_number(vy) and finite_number(vz) then
                    local e=job.garage.entrance
                    local nx,ny=front_direction(job.garage)
                    local dx,dy=vx-e[1],vy-e[2]
                    local spot=job.garage.mechanic
                    local md=spot and math.sqrt((vx-spot[1])^2+(vy-spot[2])^2) or -1
                    contact_log(string.format("delivery car entrance distance=%.2fm mechanic distance=%.2fm front offset=%.2fm; reason=%s",
                        math.sqrt(dx*dx+dy*dy),md,nx and (dx*nx+dy*ny) or 0,tostring(why)))
                end
            end
        end
        if job then reset_handoff_sample() end
        if job and job.parked_exterior and near_job_garage(x,y,z) then
            local valid,why=sale_context(job,ped,false,true)
            if talk_input(job,ped,x,y,z,dt,valid,why) then
                -- Fresh checks again in the same tick before any payment.
                local fresh,reason=sale_context(job,ped,false,true)
                if fresh then
                    job.sale_wait={elapsed=0,poll=0.25,good=0}
                    say("Inspecting the vehicle.",6,"Confirming no saved parking record.")
                    step_preflight(0,ped,in_vehicle)
                else
                    say("Handoff interrupted.",6,"Park outside beside the mechanic.")
                    record_log("talk refused: "..tostring(reason))
                end
            end
        else
            reset_talk()
        end
    end
end

vise.on_tick(function(dt)
    local p=Extra.sale_prompt
    p.eligible,p.anchor,p.next_owner,p.next_handle=false,nil,nil,nil
    Extra.game_tick(dt)
    Extra.finish_sale_prompt(dt)
end)

if type(vise.on_unload)=="function" then
    pcall(vise.on_unload,function()
        Extra.sale_prompt.eligible,Extra.sale_prompt.anchor=false,nil
        Extra.sale_prompt.retry=0
        Extra.remove_sale_prompt()
        local ok,ped=pcall(vise.native.call,"PLAYER::PLAYER_PED_ID","->h")
        if ok and ped and Leave.contact then Leave.finish(ped) end
        if ok and ped and contact and not contact.req then cleanup_contact(ped) end
        Extra.drop_blip();Extra.reap()
        -- Pending tracked requests are not reissued. The loader owns their
        -- completion; ordinary game close clears the actor and request.
    end)
end

vise.ui.on_hud(function()
    local display, extra = nil, nil
    local loading = not startup_ready
    if loading then
        display = LOAD_MESSAGE
    elseif job and job.parked_exterior and contact_hint and not job.sale_wait
        and (message_left<=0 or message=="Merchandise delivered." or message==HANDOFF_READY
            or message==HANDOFF_OUTSIDE or message==HANDOFF_STORED or contact_l2) then
        display,extra=contact_hint,contact_detail
    elseif message_left > 0 and (job or message ~= STARTUP_MESSAGE or message_left > 6) then
        display, extra = message, message_line2
    elseif pending_removal then
        if pending_removal.phase=="fade" then
            display,extra="Payment secured. Preparing sale.",receipt_line(pending_removal)
        else
            display,extra="Payment secured. Finalising sale.",receipt_line(pending_removal)
        end
    elseif job and job.parked_exterior and contact_hint and not job.sale_wait then
        display,extra=contact_hint,contact_detail
    elseif job and job.handoff_state == "ready" then
        display, extra = HANDOFF_READY, payout_line()
    elseif job and job.handoff_state == "outside" then
        display, extra = HANDOFF_OUTSIDE, HANDOFF_OUTSIDE_LINE
    elseif job and job.handoff_state == "stored" then
        display, extra = HANDOFF_STORED, HANDOFF_STORED_LINE
    elseif not job and garage_hint then
        display = sale_review_required and "Sale requires review. See log." or garage_hint
    elseif message_left > 0 then
        display, extra = message, message_line2
    end
    if not loading and contact_label and job then
        -- Only cached projection values are consumed inside the HUD callback.
        local lx,ly=contact_label.x,contact_label.y
        vise.ui.draw_rect(lx-72,ly-39,144,35,0.02,0.025,0.035,0.80,5)
        local pushed=chop_font and vise.ui.push_font(chop_font)
        vise.ui.draw_text(lx-62,ly-36,"MECHANIC",1.0,1.0,1.0,1.0)
        if pushed then vise.ui.pop_font() end
    end
    if not loading then Extra.draw_sale_prompt() end
    local persistent_sale = display=="TRIANGLE  |  Chop up stolen vehicle" and Extra.sale_prompt.eligible
    if display=="TRIANGLE  |  Chop up stolen vehicle" then
        -- No stale or duplicated action text. If projection is off-screen
        -- and native registration is not confirmed, use a persistent HUD hint.
        if not persistent_sale or Extra.sale_prompt.confirmed or Extra.sale_prompt.anchor
            or (Extra.sale_prompt.native_enabled and not Extra.sale_prompt.failed) then
            display,extra=nil,nil
        end
    end
    local alpha = persistent_sale and 1 or (display and Extra.alpha(display, extra) or 1)
    if display and alpha > 0 then
        -- Early Luau loading notice: upper-left, near VIModLoader's debug box.
        -- Normal gameplay messages: upper-right under the BuckMe / cash HUD.
        local x, y = loading and 64 or 1320, 164
        local panel_width = loading and 350 or 580
        local line1, line2, line3 = display, extra, nil
        if loading and display == LOAD_MESSAGE then
            -- Keep the longer release title inside the original loading panel.
            line1, line2 = "Chop Shop - Job", "(Official Release)"
        elseif display == GARAGE_HINT_OUTSIDE then
            line1, line2 = "Head inside.", "There's work waiting."
        elseif display:sub(1, 15) == "Sale complete: " then
            -- Presentation only: the original receipt, including the diagnostic
            -- exterior hand-off suffix, remains intact for the sale log.
            line1 = display:gsub(" %(exterior hand%-off%)$", "")
        elseif display == "Source a vehicle from another neighbourhood." then
            -- Wrap this longer briefing to fit the existing HUD width.
            line1, line2, line3 = "Source a vehicle from", "another neighbourhood.", "Bring it back to your mechanic."
        elseif display == "Exit your vehicle to start the Chop Job." then
            line1, line2 = "Exit your vehicle to start", "the Chop Job."
        end
        vise.ui.draw_rect(x - 10, y - 7, panel_width, line3 and 114 or (line2 and 80 or 46), 0.02, 0.025, 0.035, 0.72 * alpha, 6)
        local function draw_lines()
            vise.ui.draw_text(x, y, line1, 1.0, 1.0, 1.0, alpha)
            if line2 then
                vise.ui.draw_text(x, y + 34, line2, 1.0, 1.0, 1.0, alpha)
            end
            if line3 then
                vise.ui.draw_text(x, y + 68, line3, 1.0, 1.0, 1.0, alpha)
            end
        end
        if chop_font then
            if vise.ui.push_font(chop_font) then
                draw_lines()
                vise.ui.pop_font()
            else
                draw_lines()
            end
        else
            draw_lines()
        end
    end
end)
