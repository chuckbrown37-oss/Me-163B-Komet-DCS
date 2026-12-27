-- Me 163B test mod: declares the plugin and loads the aircraft.
-- Flight model: our own, in bin/Me163FM.dll, set up by FM/config.lua. Computer pilots still use the basic one.
local ID = 'Me-163B'

declare_plugin(ID, {
    installed     = true,
    dirName       = current_mod_path,
    state         = 'installed',
    version       = '0.3.24.1',
    displayName   = _('Me 163B'),
    shortName     = 'Me 163B',
    fileMenuName  = _('Me 163B'),
    developerName = _('PaleRider37 Studios'),
    info          = _('Messerschmitt Me 163B rocket fighter by PaleRider37 Studios. Early test version, free of charge. Contact: see README. THIS MATERIAL IS NOT MADE OR SUPPORTED BY TFC.'),
    binaries      = { 'Me163FM' },
    InputProfiles = { [ID] = current_mod_path .. '/Input' },
    Missions      = { { name = _('Me 163B'), dir = 'Missions', CLSID = '{Me-163B missions}' } },      -- Missions/QuickStart: Instant Action
    Skins         = { { name = _('Me 163B'), dir = 'Skins/1' } },
    Options       = { { name = _('Me 163B'), nameId = ID, dir = 'Options', CLSID = '{Me-163B options}' } },
    LogBook       = { { name = _('Me 163B'), type = ID } },
})

mount_vfs_model_path(current_mod_path .. '/Shapes')
mount_vfs_model_path(current_mod_path .. '/Cockpit/Shapes')
mount_vfs_texture_path(current_mod_path .. '/Textures')
mount_vfs_texture_path(current_mod_path .. '/Skins/1/ME')
mount_vfs_liveries_path(current_mod_path .. '/Liveries')

local cfg_path = current_mod_path .. '/FM/config.lua'
dofile(cfg_path)                                 -- fills the table FM
FM[1]          = ID
FM[2]          = 'Me163FM'
FM.config_path = cfg_path

dofile(current_mod_path .. '/Me-163B.lua')
dofile(current_mod_path .. '/Views.lua')
make_view_settings(ID, ViewSettings, SnapViews)
make_flyable(ID, current_mod_path .. '/Cockpit/Scripts/', FM, current_mod_path .. '/comm.lua')

plugin_done()
