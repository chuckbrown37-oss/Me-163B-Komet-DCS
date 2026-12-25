-- Shown in the mission editor's payload list.
local unitPayloads = {
    ['name'] = 'Me-163B-AI',
    ['payloads'] = {
        [1] = {
            ['name'] = 'Rocket trail',
            ['pylons'] = {
                [1] = { ['CLSID'] = '{ME163_TRAIL_THIN}', ['num'] = 1 },
                [2] = { ['CLSID'] = '{ME163_TRAIL_FULL}', ['num'] = 2 },
            },
            ['tasks'] = { [1] = 10, [2] = 11, [3] = 18, [4] = 19 },
        },
    },
    ['tasks'] = {},
    ['unitType'] = 'Me-163B-AI',
}
return unitPayloads
