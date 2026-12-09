#!/usr/bin/env bash

pactl list cards 2>/dev/null | awk '
    BEGIN { printf "{"; first = 1 }
    /Name: bluez_card/ {
        if (match($0, /bluez_card\.[0-9A-Fa-f_]+/)) {
            mac = substr($0, RSTART + 11, RLENGTH - 11)
            gsub(/_/, ":", mac)
            mac = tolower(mac)
            found = 1
        }
    }
    found && /Active Profile:/ {
        sub(/.*Active Profile: /, "")
        prof = $0
        if (prof ~ /a2dp/) prof = "Hi-Fi (A2DP)"
        else if (prof ~ /headset|hfp|hsp/) prof = "Headset (HFP)"
        else if (prof == "off") prof = "None"
        else prof = "Connected"

        if (!first) printf ","
        printf "\"%s\":\"%s\"", mac, prof
        first = 0
        found = 0
    }
    END { printf "}\n" }
'
