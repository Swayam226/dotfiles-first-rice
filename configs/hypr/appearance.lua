-- Catppuccin Mocha
-- Step 23.1: Compositor appearance

hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 2,

        col = {
            active_border = "rgba(cba6f7ff)",
            inactive_border = "rgba(45475aff)",
        },
    },

    decoration = {
        rounding = 8,
        rounding_power = 2.5,

        active_opacity = 1.0,
        inactive_opacity = 1.0,
        fullscreen_opacity = 1.0,

        dim_inactive = false,

        shadow = {
            enabled = true,
            range = 12,
            render_power = 3,
            color = "rgba(11111b99)",
        },

        blur = {
            enabled = true,
            size = 5,
            passes = 2,
        },
    },

    animations = {
        enabled = true,
    },
})

-- Smooth curves without overshoot

hl.curve("rice_out", {
    type = "bezier",
    points = {
        {0.22, 1.0},
        {0.36, 1.0},
    },
})

hl.curve("rice_inout", {
    type = "bezier",
    points = {
        {0.4, 0.0},
        {0.2, 1.0},
    },
})

-- Window animations

hl.animation({
    leaf = "windows",
    enabled = true,
    speed = 2.5,
    bezier = "rice_out",
})

hl.animation({
    leaf = "windowsIn",
    enabled = true,
    speed = 2.5,
    bezier = "rice_out",
    style = "popin 94%",
})

hl.animation({
    leaf = "windowsOut",
    enabled = true,
    speed = 1.6,
    bezier = "rice_inout",
    style = "popin 94%",
})

hl.animation({
    leaf = "windowsMove",
    enabled = true,
    speed = 2.2,
    bezier = "rice_out",
})

-- Fade and focus transitions

hl.animation({
    leaf = "fade",
    enabled = true,
    speed = 1.8,
    bezier = "rice_out",
})

hl.animation({
    leaf = "border",
    enabled = true,
    speed = 1.5,
    bezier = "rice_out",
})

-- Workspace transitions

hl.animation({
    leaf = "workspaces",
    enabled = true,
    speed = 2.8,
    bezier = "rice_inout",
    style = "slidefade 15%",
})

hl.animation({
    leaf = "workspacesIn",
    enabled = true,
    speed = 2.8,
    bezier = "rice_inout",
    style = "slidefade 15%",
})

hl.animation({
    leaf = "workspacesOut",
    enabled = true,
    speed = 2.8,
    bezier = "rice_inout",
    style = "slidefade 15%",
})




