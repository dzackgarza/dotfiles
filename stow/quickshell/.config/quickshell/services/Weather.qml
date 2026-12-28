pragma Singleton

import "root:/config"
import "root:/utils"
import Quickshell
import QtQuick

Singleton {
    id: root

    property string loc
    property string icon
    property string description
    property real temperature

    function reload(): void {
        if (Config.dashboard.weatherLocation)
            loc = Config.dashboard.weatherLocation;
        else description = "Set a weather location";
    }

    onLocChanged: Requests.get(`https://wttr.in/${loc}?format=j1`, text => {
        const json = JSON.parse(text).current_condition[0];
        icon = Icons.getWeatherIcon(json.weatherCode);
        description = json.weatherDesc[0].value;
        temperature = parseFloat(json.temp_C);
    })

    Component.onCompleted: reload()

    ElapsedTimer {
        id: timer
    }
}
