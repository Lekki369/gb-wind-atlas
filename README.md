# GB Wind Atlas

A live map of wind power in Great Britain and the weather behind it, with a
seven-day replay, a wind forecast scored against the official one, what
electricity costs when the wind blows, every calm day since 2009, and what the
current El Niño is doing to the weather. Built with Flutter for web, iOS and
Android.

**[Open the live site](https://lekki369.github.io/gb-wind-atlas/)**

![The map on 28 December 2026: 16.9 GW of wind, 60% of the electricity generated.](web/preview.jpg)

## The original work

GB Wind Atlas is modelled on **[StromAtlas](https://hillol.de/stromatlas/)**
([its code](https://github.com/hjsarker/stromatlas)), a live map of Germany's
electricity by [Hillol Sarker Jogesh](https://hillol.de/). These parts follow it:

- live generation by source, next to demand
- a map of the wind farms, with moving flows to other countries
- a seven-day replay
- prices next to wind
- the official wind forecast

The calendar of calm days follows
**[StromNetz Live](https://stromnetz-live.de/)**, a site about Germany's grid by
Mikhail Solovev. Its limits for a calm day and a dark day are used here too.

This project does not use either site's code, maps or icons. It adds its own wind
forecast, scored against the official one, the wind and air pressure across the
whole map, the weather behind each calm day, how calm past days would be with
today's wind farms, and what El Niño is doing to the weather.

## Run it

```sh
flutter pub get
flutter run -d chrome
```

## Test and build

```sh
flutter analyze
flutter test
flutter build web --release
```

`build/web` is a static site, so any static host can serve it.

## Publish it

`.github/workflows/publish.yml` tests, builds and publishes the site to GitHub
Pages. GitHub's free plan only does this for a public repository.

1. In the repository's settings, open Pages and set the source to GitHub Actions.
2. Push to `main`.

| The job runs | What it does |
| --- | --- |
| After a push to `main` | Tests and builds the app, then does the hourly work. NOAA's data and the calm days are always refreshed |
| Every hour | Publishes a new backup of the newest readings, and refreshes whatever else is due |

GitHub starts scheduled runs late and skips some. So every run checks what is due,
and no file waits for one particular run:

| Data | Due when |
| --- | --- |
| NOAA's data | It is six hours old |
| The calm days | Yesterday is missing, from 03:00 UTC |
| The wind model | The next week has none, from 03:00 UTC on Saturday |

Scheduled runs reuse the tested build. If a source is down, its last good file
stays and the next run tries again. If a run fails, the last site stays up.

GitHub pauses scheduled jobs after 60 days without a change to the repository, and
sends an email first. The site keeps working from the live sources, but its backup,
NOAA's data, the calm days and the wind model stop updating. To start them again,
push a change or press Enable on the workflow's page.

### Phone builds

A phone app is not served from the site, so give it the address of the data:

```sh
flutter build apk --dart-define=PUBLISHED_FILES=https://lekki369.github.io/gb-wind-atlas/data/
```

## How it is organised

| Folder | What it holds |
| --- | --- |
| `lib/core` | Theme, navigation, UK time, loading and saving data, and shared widgets |
| `lib/features/overview` | The main screen: live wind, the generation mix, demand and trade |
| `lib/features/grid_map` | The map: weather, wind farms, turbines, cables and planned output |
| `lib/features/forecast` | Our wind forecast, the official one, and how close each was |
| `lib/features/market` | The Prices page: price against wind, below-zero periods and daily averages |
| `lib/features/calm_days` | The Calm days page: a calendar since 2009, and the weather map of each day |
| `lib/features/replay` | The half hour on screen, and playing through the week |
| `lib/features/climate` | El Niño strength, world impacts and the link to British wind |
| `lib/features/about` | Where each number comes from, how to read it, and credits |
| `tool` | Scripts that build the bundled data, the backup and the icons |
| `research` | The wind forecast model, the record of calm days, and the study behind the British wind comparison |

Opening the app, coming back to it or pressing refresh runs `OverviewNotifier`,
which asks `GenerationRepository` for seven full UK days and today. It downloads
only the days it does not have. Wind still shows when only the demand or price feed
is down.

Every live source loads through `Copies`, which tries three places in order: a
saved copy that is still fresh, the source itself, then the newer of the saved copy
and the one published beside the app. `tool/build_backup.dart` makes the published
ones with the same repositories, so the app can always read them. Planned output for
each wind farm has no copy.

`WeatherRepository` downloads wind 100 m up and air pressure for 180 points around
Britain and for each wind farm, then reuses that copy for three hours. The points
are close enough for drawing arrows and pressure lines, but not for reading the
wind at a farm, which is why each farm has its own.

`replayProvider` holds the half hour on screen. The figures, weather, wind farms,
cables and prices all read from it, so they always show the same moment. The
weather model gives one value an hour, which stands for the half hour before it
and the one after.

A wind farm has its own address, for example `/#/?farm=hornsea-2`.

## The forecast

`research/wind_forecast.py` learns how much power wind farms make at each wind
speed and writes what it learned to `assets/wind_model.json`. The app applies that
to the newest weather. `test/unit/wind_model_test.dart` checks that Dart and Python
give the same megawatts.

Both forecasts are for what the wind could generate: output plus the power that
the grid told farms to turn down. Comparing them with output alone would make both
look about 1.5 GW too high.

| 1 September to 27 December 2026 | Average error | Bias |
| --- | --- | --- |
| Our forecast | 755 MW | 101 MW too low |
| Official forecast | 829 MW | 189 MW too low |
| Same as the day before | 5,504 MW | 108 MW too low |

The wind could have generated 11,740 MW on average. Our average error was 74 MW
smaller than the official one, but the 95% range runs from 157 MW smaller to 25 MW
larger, so the gap could be chance. Ours was closer in September and December, and
the official one was slightly closer in October and November.

Both forecasts used what was known 17 to 26 hours ahead, and our model had not seen
the days it was scored on. One change came after the first test on these months, as
the script explains.

The model needs fitting again every week, because new wind farms keep starting up.
The publishing job does it. Run the script yourself after changing
`wind_farms.json`.

## Calm days

On a calm day, wind makes less than 12% of the electricity supplied. On a dark day,
solar makes less than 8%. Britain had 245 calm days in 2016 and 30 in 2026, up to 28
December.

To find out whether that is the weather or the wind farms, `research/calm_days.py`
learns how much power wind farms make at each wind speed. Then it gives the wind
farms of December 2026 the wind of every hour since 2009. In that weather, they
would have had 28 to 68 calm days a year, with no fall over time. So the change
comes from new wind farms, not from windier weather.

| Test on 353 days of 2026 that the model had not seen | |
| --- | --- |
| Average error of a day's power | 511 MW, when the wind could have made 11,810 MW |
| Calm days that it found | 27 of 28 |
| Other days that it called calm | 3 |

One change came after the first test on these days, as the script explains, so the
numbers may flatter the model a little.

Each day also has a Lamb weather type, such as high pressure or a south-westerly
wind, worked out from the air pressure at midday. It is the same type as in the
University of East Anglia's [list](https://crudata.uea.ac.uk/cru/data/lwt/) on 99% of
the 2,191 days from 2009 to 2014.

`tool/build_calm_days.py` adds the newest days, and the publishing job runs it every
day. The record of past weather, ERA5, is about six days late. Until it is in, the
newest days use a forecast model and can change a little.

## Data

| File or source | Updated by |
| --- | --- |
| Elexon generation, demand and market price | The app, every five minutes |
| Elexon planned output for each wind farm | The app, one day at a time |
| Weather from ECMWF's IFS model, through Open-Meteo | The app, at most every three hours |
| Elexon official wind forecast and turned-down power | The Forecast page, at most every half hour |
| Wind as it was forecast a day ahead, through Open-Meteo | The Forecast page, once or twice a day |
| Weather map of a past day, through Open-Meteo | The Calm days page, once for each day that is opened |
| `assets/calm_days.json` (NESO, ERA5 through Open-Meteo) | `python3 tool/build_calm_days.py`, or `python3 research/calm_days.py` to build all of it again |
| `assets/wind_model.json` (Elexon, Open-Meteo) | `python3 research/wind_forecast.py` |
| `assets/wind_farms.json` (government planning database, Elexon) | `python3 tool/build_wind_farms.py` |
| `assets/turbines.json` (OpenStreetMap) | `python3 tool/build_turbines.py` |
| `assets/gb_map.json` (Natural Earth) | `python3 tool/build_gb_map.py` |
| `assets/climate.json` (NOAA) | `python3 tool/build_climate.py` |
| `assets/uk_wind.json` (NASA POWER, NOAA) | `python3 research/el_nino_uk_wind.py` |
| `assets/world_land.json` (Natural Earth) | `python3 tool/build_land.py` |
| `assets/el_nino_impacts.json` (WMO, UN News, NOAA) | By hand |
| `fonts` (Roboto from Flutter, cut down to Latin characters) | `hb-subset`, from HarfBuzz |
| Icons for web, iOS and Android | `tool/build_icons.sh`, from `web/icon.svg` |

The publishing job runs the scripts for `climate.json`, `calm_days.json` and
`wind_model.json`. The app reads the published files first and falls back to the ones
in `assets`, so commit new ones there now and then.

Elexon writes a price of zero with no volume when too little was traded to set a
price. The app treats that as a missing price, and a day with one shows no
average.

Open-Meteo's free service is for non-commercial use and allows 10,000 calls a day.
Every point in a request counts as one call. Opening the app without a saved copy
uses 234, opening the Forecast page uses 54 more, and each day opened on the Calm
days page uses 36. The first run of the forecast script uses about 1,800. Keep
Open-Meteo's link wherever the weather is shown.

Planned output is what an operator told the grid it would generate. It is not a
measurement, so the app always calls it planned.

Run `build_turbines.py` before `build_wind_farms.py`, which stops if a wind farm
has no mapped turbines around it. The planning database puts several offshore
farms 20 to 130 km from their turbines, so their positions are set in the script.

`turbines.json` is © OpenStreetMap contributors under the Open Database Licence.
Keep the credit on the map, and share any changed version of that file under the
same licence.

NOAA's files cannot be read from a browser, which is why a job converts them.

When you edit the impacts, give each one a source, link and date, and update
`reviewed`.

## Licence

The code is under the [MIT licence](LICENSE), so you can use, change and share it as
long as you keep the copyright notice.

The data and the font are not covered by it. They keep their owners' terms. The
site's [About page](https://lekki369.github.io/gb-wind-atlas/#/about) lists the
data's, with links, and Roboto's are in `fonts/Roboto_LICENSE.txt`.
