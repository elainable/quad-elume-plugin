--[[
	Leaks - a destroyed element nobody refers to is collected, whatever was bound to it.
]]

const fake = require("./fake")
const TweenPlayer = require("../src/TweenPlayer")
const quad: any = fake.newQuad()

const COUNT = 100
-- luau-analyze does not know this global
const collect: any = (getfenv() :: any).collectgarbage

-- Makes and destroys elements, then counts the ones still alive after a full collection
const function survivors(make: () -> any): number
    const alive: { [any]: true } = setmetatable({}, { __mode = "k" }) :: any
    const function once()
        const inst = make()
        alive[inst] = true
        quad.Backend.nativeDispose(inst)
    end

    for _ = 1, COUNT do
        once()
    end
    fake.now += 5
    TweenPlayer.step()
    for _ = 1, 5 do
        collect("collect")
    end

    local count = 0
    for _ in alive do
        count += 1
    end
    return count
end

const function check(make: () -> any)
    const count = survivors(make)
    assert(count == 0, `{count} of {COUNT} destroyed elements are still alive`)
end

print("=== 1. 아무것도 안 묶은 원소 ===")
check(function()
    return quad.Elem "Frame" { Name = "a" }
end)

print("=== 2. 살아 있는 Source를 묶은 원소 ===")
const shared = quad.Source("a")
check(function()
    return quad.Elem "Frame" { Name = shared }
end)

const function tweened(): any
    local started = 0
    const frame = quad.Elem "Frame" { BackgroundTransparency = 0 }
    TweenPlayer.write(frame, "BackgroundTransparency", quad.Tween {
        Value = 1,
        Time = 1,
        Started = function()
            started += 1
        end,
    })
    assert(started == 1, "the tween did not start")
    return frame
end

print("=== 3. Tween이 끝난 원소 ===")
check(function()
    const frame = tweened()
    fake.now += 5
    TweenPlayer.step()
    assert(frame.BackgroundTransparency == 1)
    return frame
end)

print("=== 4. Tween 도중에 Destroy한 원소 ===")
check(tweened)
