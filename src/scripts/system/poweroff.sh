#!/usr/bin/env bash

exec bash "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/power.sh" poweroff
