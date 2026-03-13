import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Widgets

PluginSettings {
    id: root
    pluginId: "pieMenu"

    // --- Appearance ---

    SliderSetting {
        settingKey: "iconSize"
        label: "Icon Size"
        defaultValue: 48
        minimum: 24
        maximum: 96
        unit: "px"
    }

    SliderSetting {
        settingKey: "iconSpacing"
        label: "Icon Spacing"
        defaultValue: 75
        minimum: 50
        maximum: 120
        unit: "px"
    }

    SliderSetting {
        settingKey: "hoverOffset"
        label: "Hover Offset"
        defaultValue: 25
        minimum: 0
        maximum: 60
        unit: "px"
    }

    SliderSetting {
        settingKey: "animationSpeed"
        label: "Animation Speed"
        defaultValue: 25
        minimum: 5
        maximum: 50
        unit: "%"
    }

    ToggleSetting {
        settingKey: "showLabels"
        label: "Show App Labels"
        defaultValue: false
    }

    ToggleSetting {
        settingKey: "showSegments"
        label: "Show Pie Segments"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showBackground"
        label: "Dimmed Background"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "iconOnlyHighlight"
        label: "Icon-Only Highlight"
        defaultValue: false
    }

    ToggleSetting {
        settingKey: "glowEnabled"
        label: "Icon Glow on Hover"
        defaultValue: true
    }

    SliderSetting {
        settingKey: "glowRadius"
        label: "Glow Amount"
        defaultValue: 12
        minimum: 4
        maximum: 32
        unit: "px"
    }

    SliderSetting {
        settingKey: "segmentOpacity"
        label: "Segment Opacity"
        defaultValue: 92
        minimum: 40
        maximum: 100
        unit: "%"
    }

    SliderSetting {
        settingKey: "backgroundDim"
        label: "Background Dim"
        defaultValue: 35
        minimum: 0
        maximum: 80
        unit: "%"
    }
}
