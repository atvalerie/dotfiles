// Weather under the search box, from Open-Meteo like the desktop weather widget
// (no key; only the location's coordinates are sent). Cached for 15 minutes so
// opening tabs doesn't hit the API each time.
"use strict";

(() => {
  const loc = window.CINDER.location;
  if (!loc) return;
  const KEY = "cinder-weather-2";

  // WMO weather codes, same glyphs and words as quickshell/widgets/WeatherWidget.qml
  function glyph(code, day) {
    if (code === 0 || code === 1) return day ? "\u{f0599}" : "\u{f0594}";
    if (code === 2) return day ? "\u{f0595}" : "\u{f0f31}";
    if (code === 3) return "\u{f0590}";
    if (code === 45 || code === 48) return "\u{f0591}";
    if (code >= 51 && code <= 57) return "\u{f0597}";
    if (code >= 61 && code <= 67) return code >= 65 ? "\u{f0596}" : "\u{f0597}";
    if (code >= 71 && code <= 77) return "\u{f0598}";
    if (code >= 80 && code <= 82) return "\u{f0596}";
    if (code === 85 || code === 86) return "\u{f0f36}";
    if (code >= 95) return "\u{f067e}";
    return "\u{f0590}";
  }
  const WORDS = { 0: "Clear", 1: "Mostly clear", 2: "Partly cloudy", 3: "Overcast", 45: "Fog", 48: "Icy fog",
    51: "Light drizzle", 53: "Drizzle", 55: "Heavy drizzle", 56: "Freezing drizzle", 57: "Freezing drizzle",
    61: "Light rain", 63: "Rain", 65: "Heavy rain", 66: "Freezing rain", 67: "Freezing rain",
    71: "Light snow", 73: "Snow", 75: "Heavy snow", 77: "Snow grains",
    80: "Showers", 81: "Showers", 82: "Heavy showers", 85: "Snow showers", 86: "Snow showers",
    95: "Thunderstorm", 96: "Thunderstorm", 99: "Thunderstorm" };
  const deg = v => { const r = Math.round(v); return (r < 0 ? "−" : "") + Math.abs(r) + "°"; };
  const $ = id => document.getElementById(id);

  function show(wx) {
    const c = wx.current, h = wx.hourly;
    $("wglyph").textContent = glyph(c.weather_code, c.is_day);
    $("wdeg").textContent = deg(c.temperature_2m);
    $("wfeels").textContent = "feels " + deg(c.apparent_temperature);
    $("wwords").textContent = WORDS[c.weather_code] || "";
    $("whl").textContent = wx.daily ? "H " + deg(wx.daily.temperature_2m_max[0]) + "   L "
      + deg(wx.daily.temperature_2m_min[0]) + "   " + Math.round(c.wind_speed_10m) + " km/h" : "";
    const hours = $("hours");
    hours.replaceChildren();
    // every second hour from now, like the desktop widget
    const now = Date.now();
    let shown = 0, skip = 1;
    for (let i = 0; i < h.time.length && shown < 6; i++) {
      const t = new Date(h.time[i]);
      if (t.getTime() <= now) continue;
      if (skip++ % 2) continue;
      const d = document.createElement("div");
      d.innerHTML = '<span class="t"></span><span class="g"></span><span class="d"></span>';
      d.children[0].textContent = String(t.getHours()).padStart(2, "0");
      d.children[1].textContent = glyph(h.weather_code[i], h.is_day[i]);
      d.children[2].textContent = deg(h.temperature_2m[i]);
      hours.append(d);
      shown++;
    }
    $("weather").hidden = false;
  }

  async function fetchWx() {
    const url = "https://api.open-meteo.com/v1/forecast?latitude=" + loc.lat + "&longitude=" + loc.lon
      + "&current=temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m"
      + "&hourly=temperature_2m,weather_code,is_day&forecast_hours=14"
      + "&daily=temperature_2m_max,temperature_2m_min&forecast_days=1"
      + "&timezone=auto";
    const r = await fetch(url);
    if (!r.ok) throw new Error(r.status);
    const wx = await r.json();
    localStorage.setItem(KEY, JSON.stringify({ at: Date.now(), wx }));
    return wx;
  }

  let cached = null;
  try { cached = JSON.parse(localStorage.getItem(KEY)); } catch (e) {}
  if (cached) show(cached.wx);
  if (!cached || Date.now() - cached.at > 15 * 60000) fetchWx().then(show, () => {});
})();
