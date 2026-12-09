"use strict";

const places = {
  coast: { name: "애월 해안 산책", tag: "산책", point: [116, 88], driveMinutes: 12, note: "검은 용암 바위 사이로 파도가 보이는 해안 산책 구간." },
  cafe: { name: "애월 로컬 카페", tag: "실내", point: [179, 113], driveMinutes: 9, image: "cafe.webp", note: "창가에 앉아 해안 풍경을 바라볼 수 있는 카페 예시." },
  sunset: { name: "해안 노을 전망", tag: "노을", point: [66, 124], driveMinutes: 18, note: "서쪽으로 시야가 트인 해안에서 일몰을 기다리는 구간." },
  gallery: { name: "실내 전시", tag: "전시", point: [228, 88], driveMinutes: 15, note: "비를 피하며 제주 작가의 전시를 둘러보는 장소 예시." },
  books: { name: "동네 책방", tag: "책방", point: [260, 65], driveMinutes: 16, image: "bookshop.webp", note: "제주를 다룬 독립 출판물을 만나볼 수 있는 동네 책방 예시." },
  food: { name: "제주 로컬 식당", tag: "식사", point: [296, 136], driveMinutes: 19, note: "제철 식재료를 활용한 식사를 즐기는 장소 예시." },
  oreum: { name: "애월 오름 산책", tag: "오름", point: [327, 120], driveMinutes: 28, note: "날씨가 맑을 때 들러 언덕 위 풍경을 감상하는 산책 구간." },
  path: { name: "마을 돌담길", tag: "산책", point: [302, 90], driveMinutes: 24, note: "제주 돌담을 따라 천천히 걷는 마을 산책 구간." },
  bike: { name: "해안 자전거길", tag: "자전거", point: [92, 116], driveMinutes: 15, note: "바다를 보며 달리는 해안 자전거 구간 예시." },
  brunch: { name: "로컬 브런치", tag: "식사", point: [191, 89], driveMinutes: 10, note: "제주 식재료를 활용한 브런치 가게 예시." },
  market: { name: "애월시장 간식", tag: "간식", point: [243, 130], driveMinutes: 17, note: "동네 시장에서 제주 간식을 맛보는 코스 예시." },
  forest: { name: "숲길 산책", tag: "숲", point: [270, 124], driveMinutes: 16, note: "나무 그늘 아래에서 숨을 고르며 천천히 걷는 구간 예시." },
  garden: { name: "조용한 정원", tag: "정원", point: [208, 110], driveMinutes: 13, note: "제주 돌담과 나무 사이에서 쉬어가는 정원 예시." },
  bath: { name: "돌담 족욕", tag: "휴식", point: [311, 149], driveMinutes: 18, note: "산책 후 몸을 따뜻하게 풀 수 있는 족욕 공간 예시." },
};

const conditions = {
  weather: {
    clear: { label: "맑음", icon: "☀", badge: "플랜 A · 맑음", route: "애월 바다 산책", ids: ["coast", "cafe", "sunset", "food", "oreum"] },
    cloud: { label: "흐림", icon: "☁", badge: "플랜 A · 흐림", route: "흐린 날 애월 산책", ids: ["coast", "cafe", "books", "path", "food"] },
    rain: { label: "비", icon: "☂", badge: "플랜 B · 비", route: "비 오는 날 실내 여행", ids: ["gallery", "cafe", "books", "food"] },
    wind: { label: "강풍", icon: "≋", badge: "플랜 B · 강풍", route: "바람 피하는 동네 여행", ids: ["books", "gallery", "cafe", "food"] },
    snow: { label: "눈", icon: "❄", badge: "플랜 B · 눈", route: "눈 오는 날 따뜻한 실내 코스", ids: ["cafe", "gallery", "food", "books"] },
    fog: { label: "안개", icon: "≋", badge: "플랜 B · 안개", route: "안개 낀 날 실내 코스", ids: ["gallery", "cafe", "books", "food"] },
  },
  mood: {
    activity: { label: "액티비티", route: "애월 해안 액티비티", ids: ["coast", "bike", "sunset", "oreum", "path"] },
    food: { label: "맛집 탐방", route: "애월 한 끼 탐방", ids: ["brunch", "market", "food", "cafe"] },
    wellness: { label: "웰니스", route: "숲과 돌담 사이 쉼", ids: ["forest", "garden", "bath", "cafe", "path"] },
  },
};

const regions = {
  east: { label: "동쪽", area: "성산", latitude: 33.46, longitude: 126.93, sample: "snow" },
  west: { label: "서쪽", area: "애월", latitude: 33.46, longitude: 126.31, sample: "cloud" },
  south: { label: "남쪽", area: "서귀포", latitude: 33.25, longitude: 126.56, sample: "clear" },
  north: { label: "북쪽", area: "제주시", latitude: 33.50, longitude: 126.53, sample: "wind" },
};
const modes = { mood: { label: "로컬 무드" }, weather: { label: "날씨 지도" } };
const legacyMoods = {
  quiet: { route: "애월 느린 산책", ids: ["coast", "cafe", "path", "books", "oreum"] },
  books: { route: "책방과 카페 사이", ids: ["books", "cafe", "gallery", "food", "path"] },
  cafe: { route: "카페에서 바다까지", ids: ["cafe", "coast", "books", "sunset", "food"] },
  sunset: { route: "애월 노을 여행", ids: ["cafe", "coast", "sunset", "books", "path"] },
};
const durations = { half: { label: "반일" }, full: { label: "하루" }, custom: { label: "맞춤" } };
const distances = { 20: { label: "차로 20분 이내" }, 35: { label: "차로 35분 이내" } };
const transports = {
  car: { label: "렌터카", icon: "▣", ratio: 1 },
  bus: { label: "버스", icon: "▥", ratio: 1.8 },
  walk: { label: "도보", icon: "↟", ratio: 4.2 },
};

function readStorage(key, fallback) {
  try { return JSON.parse(localStorage.getItem(key)) ?? fallback; }
  catch { return fallback; }
}

function writeStorage(key, value) {
  try { localStorage.setItem(key, JSON.stringify(value)); }
  catch { /* The demo remains usable for this session. */ }
}

const state = {
  mode: "mood", region: "west", weather: regions.west.sample, mood: "activity", distance: "20",
  duration: "half", transport: "car", customIds: null,
};
let screen;
let liveEnabled = false;
let weatherDetails = { status: "sample" };
let weatherRequest;
let locationRequest = 0;
let regionChanges = 0;

const storedRoutes = readStorage("jejusai-routes", []);
let saved = Array.isArray(storedRoutes) ? storedRoutes : [];
let theme = readStorage("jejusai-theme", matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light");
let activeRoute;
let toastTimer;
const $ = (id) => document.getElementById(id);
const motion = matchMedia("(prefers-reduced-motion: reduce)");
const origin = [158, 63];

function placeName(id) {
  const name = places[id].name;
  if (state.region === "west") return name;
  const area = regions[state.region].area;
  if (id === "market") return `${area} 시장 간식`;
  return /^애월|^제주 /.test(name) ? name.replace(/^(애월|제주)/, area) : `${area} ${name}`;
}

function routeForSelection() {
  const condition = conditions[state.mode][state[state.mode]] ?? legacyMoods[state.mood];
  const accessible = state.mode === "mood"
    ? condition.ids.filter((id) => places[id].driveMinutes <= Number(state.distance))
    : condition.ids;
  const defaults = accessible.slice(0, 3);
  const chosen = state.customIds?.filter((id) => accessible.includes(id)) ?? defaults;
  const ids = state.duration === "custom" ? chosen : state.duration === "full" ? accessible : defaults;
  const transport = transports[state.transport];
  const legs = ids.map((id, index) => {
    const place = places[id];
    const previous = index ? places[ids[index - 1]].point : origin;
    const distance = Math.hypot(place.point[0] - previous[0], place.point[1] - previous[1]);
    const carMinutes = index ? Math.max(4, Math.round(distance / 9)) : place.driveMinutes;
    return Math.round(carMinutes * transport.ratio);
  });
  const area = regions[state.region].area;
  const routeName = state.region === "west" || condition.route.includes("애월")
    ? condition.route.replace("애월", area)
    : `${area} ${condition.route}`;
  const title = `${routeName} · ${durations[state.duration].label}`;
  return {
    condition, accessible, ids, legs, routeName, title, total: legs.reduce((sum, value) => sum + value, 0),
    key: [...(state.region === "west" ? [] : [state.region]), state.mode, state[state.mode], state.duration, state.transport, ...ids].join(":"),
  };
}

function choiceMarkup(group, items, active) {
  return Object.entries(items).map(([key, { label, icon }]) =>
    `<button class="choice" type="button" data-group="${group}" data-option="${key}" aria-pressed="${Array.isArray(active) ? active.includes(key) : key === active}">${icon ? `<span aria-hidden="true">${icon}</span>` : ""}${label}</button>`
  ).join("");
}

function render() {
  const focused = document.activeElement;
  const { group, option } = focused?.dataset ?? {};
  const groupId = focused?.parentElement?.id;
  activeRoute = routeForSelection();
  const { condition, accessible, ids, legs, routeName, title, total } = activeRoute;
  const isWeather = state.mode === "weather";
  const region = regions[state.region];
  $("modes").innerHTML = choiceMarkup("mode", modes, state.mode);
  const regionChoices = choiceMarkup("region", regions, state.region);
  $("intro-regions").innerHTML = regionChoices;
  $("filter-regions").innerHTML = regionChoices;
  $("mood-view").hidden = isWeather;
  $("weather-view").hidden = !isWeather;
  $("selection-title").textContent = isWeather ? `${region.area} 날씨 지도` : `${region.area}, 어디로 갈까요?`;
  $("distance").innerHTML = isWeather ? "" : choiceMarkup("distance", distances, state.distance);
  const weather = conditions.weather[state.weather];
  const scene = state.weather === "fog" ? "cloud" : state.weather;
  const night = weatherDetails.isDay === false && state.weather === "clear";
  const weatherLabel = `${night ? "☾" : weather.icon} ${weather.label}`;
  $("hero").dataset.scene = scene;
  $("hero").toggleAttribute("data-night", night);
  $("intro-region").textContent = `${region.label} · ${region.area}`;
  $("intro-condition").textContent = weatherLabel;
  $("current-condition").textContent = isWeather ? weatherLabel : "탐색 조건";
  renderWeatherSource();

  const featured = conditions.mood[state.mood] ? state.mood : "activity";
  $("spot-options").querySelectorAll("button").forEach((button) => {
    button.setAttribute("aria-pressed", String(button.dataset.feature === state.mood));
  });
  const feature = $("spot-feature");
  if (feature.dataset.feature !== featured || !$("feature-caption").textContent) {
    feature.dataset.feature = featured;
    $("feature-caption").textContent = conditions.mood[featured].label;
  }
  if (isWeather) {
    $("weather-view").dataset.weather = scene;
    $("weather-view").dataset.plan = weather.badge.startsWith("플랜 B") ? "B" : "A";
    $("weather-plan").textContent = condition.badge;
    $("weather-route").textContent = routeName;
    $("weather-stops").textContent = ids.map(placeName).join(" → ");
    $("weather-pins").innerHTML = ids.map((id, index) => {
      return `<button class="map-pin" data-place="${id}" aria-label="${placeName(id)}" type="button"><span>${index + 1}</span></button>`;
    }).join("");
  }

  $("durations").innerHTML = choiceMarkup("duration", durations, state.duration);
  $("custom").hidden = state.duration !== "custom";
  $("custom-stops").innerHTML = state.duration === "custom"
    ? choiceMarkup("stop", Object.fromEntries(accessible.map((id) => [id, { label: placeName(id) }])), ids)
    : "";
  $("transports").innerHTML = choiceMarkup("transport", transports, state.transport);
  $("route-preview").textContent = `${ids.length}곳 · 이동 약 ${total}분`;
  $("route-title").textContent = title;
  $("route-total").textContent = `이동 약 ${total}분 · ${transports[state.transport].label} 기준`;
  $("stops").innerHTML = ids.map((id, index) =>
    `<li><button data-place="${id}" type="button"><span class="number">${index + 1}</span>${placeName(id)}<small>${index ? "이전 장소에서" : `${region.area} 출발`} ${legs[index]}분</small></button></li>`
  ).join("");
  $("route-map").setAttribute("aria-label", `${region.area} 출발, ${ids.map(placeName).join(", ")} 경로 예시`);
  $("route-map").parentElement.hidden = isWeather;
  updateSaveButton();
  drawMap();
  if (groupId && group && option) {
    $(groupId)?.querySelector(`[data-group="${group}"][data-option="${option}"]`)?.focus({ preventScroll: true });
  }
}

function updateSaveButton() {
  const isSaved = saved.some((route) => route.key === activeRoute.key);
  $("save-route").textContent = isSaved ? "♥  코스 저장됨" : "♡  코스 저장";
  $("save-route").setAttribute("aria-pressed", String(isSaved));
  $("saved-count").textContent = saved.length;
}

function drawMap() {
  drawTerrainMap($("route-map"));
  drawTerrainMap($("weather-map"), $("weather-pins").children);
}

function drawTerrainMap(canvas, pins) {
  const { width, height } = canvas.getBoundingClientRect();
  if (!width || !height || !activeRoute) return;

  const dpr = window.devicePixelRatio || 1;
  canvas.width = Math.round(width * dpr);
  canvas.height = Math.round(height * dpr);
  const ctx = canvas.getContext("2d");
  if (!ctx) return;
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

  // Match the square terrain image's cover crop and vertical alignment.
  const size = Math.max(width, height);
  const left = (width - size) / 2;
  const top = (height - size) * (pins ? .32 : .5);
  const project = ([x, y]) => [
    left + size * (.28 + x / 390 * .68),
    top + size * (.34 + y / 173 * .36),
  ];
  const points = [origin, ...activeRoute.ids.map((id) => places[id].point)].map(project);
  const [startX, startY] = points[0];
  ctx.beginPath();
  ctx.moveTo(startX, startY);
  points.slice(1).forEach(([x, y], index) => {
    const [previousX, previousY] = points[index];
    const bend = Math.min(14, Math.abs(x - previousX) * .22);
    ctx.quadraticCurveTo((x + previousX) / 2, (y + previousY) / 2 + bend, x, y);
  });
  ctx.lineJoin = "round";
  ctx.lineCap = "round";
  ctx.lineWidth = 8;
  ctx.strokeStyle = "#17232e88";
  ctx.stroke();
  ctx.lineWidth = 6;
  ctx.strokeStyle = "#fff6dc";
  ctx.stroke();
  ctx.lineWidth = 3;
  ctx.strokeStyle = "#243bc3";
  if (state.transport === "walk") ctx.setLineDash([2, 5]);
  if (state.transport === "bus") ctx.setLineDash([8, 4]);
  ctx.stroke();
  ctx.setLineDash([]);

  points.forEach(([x, y], index) => {
    if (index && pins) {
      const pin = pins[index - 1];
      pin.style.left = `${x}px`;
      pin.style.top = `${y}px`;
      return;
    }
    ctx.beginPath();
    ctx.arc(x, y, index ? 9 : 6, 0, Math.PI * 2);
    ctx.fillStyle = index ? "#243bc3" : "#237dcc";
    ctx.fill();
    ctx.lineWidth = 2;
    ctx.strokeStyle = "#fffaf0";
    ctx.stroke();
    if (!index) return;
    ctx.fillStyle = "#fffaf0";
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    ctx.font = "700 10px sans-serif";
    ctx.fillText(index, x, y + .5);
  });
}

function updateTheme() {
  document.documentElement.dataset.theme = theme;
  $("theme").setAttribute("aria-pressed", String(theme === "dark"));
  drawMap();
}

function notify(message) {
  clearTimeout(toastTimer);
  $("toast").textContent = message;
  $("toast").classList.add("visible");
  toastTimer = setTimeout(() => $("toast").classList.remove("visible"), 1900);
}

function showPanel(title) {
  $("panel-title").textContent = title;
  $("panel-content").replaceChildren();
  if (!$("panel").open) $("panel").showModal();
  return $("panel-content");
}

function showPlace(id) {
  const place = places[id];
  const panel = showPanel(placeName(id));
  const note = document.createElement("p");
  if (place.image) {
    const photo = document.createElement("img");
    photo.className = "place-photo";
    photo.src = place.image;
    photo.alt = "";
    panel.append(photo);
  }
  note.textContent = place.note;
  const info = document.createElement("p");
  info.textContent = `${place.tag} · ${regions[state.region].area} 출발 예시 ${place.driveMinutes}분`;
  panel.append(note, info);
}

function showSaved() {
  const panel = showPanel("저장한 코스");
  if (!saved.length) {
    const empty = document.createElement("p");
    empty.textContent = "마음에 드는 코스를 저장해 보세요.";
    panel.append(empty);
    return;
  }
  saved.forEach((route) => {
    const row = document.createElement("div");
    row.className = "saved-row";
    const open = document.createElement("button");
    open.type = "button";
    open.className = "choice";
    open.textContent = route.title;
    open.addEventListener("click", () => {
      stopLiveWeather();
      weatherDetails = { status: "saved" };
      state.region = "west";
      Object.assign(state, route.selection);
      $("panel").close();
      $("custom").open = state.duration === "custom";
      render();
      if (screen !== "select") {
        location.hash = "select";
        updateScreen();
      }
      showRoute();
    });
    const remove = document.createElement("button");
    remove.type = "button";
    remove.className = "choice";
    remove.textContent = "삭제";
    remove.setAttribute("aria-label", `${route.title} 삭제`);
    remove.addEventListener("click", () => {
      saved = saved.filter(({ key }) => key !== route.key);
      writeStorage("jejusai-routes", saved);
      updateSaveButton();
      showSaved();
      $("close-panel").focus();
    });
    row.append(open, remove);
    panel.append(row);
  });
}

function showRoute(open = true) {
  $("open-route").setAttribute("aria-expanded", String(open));
  $("route-label").textContent = open ? "코스 접기" : "코스 보기";
  $("route").hidden = !open;
  if (!open) return;
  drawMap();
  $("route").scrollIntoView({ behavior: motion.matches ? "instant" : "smooth", block: "start" });
  $("route-title").focus({ preventScroll: true });
}

function selectRegion(region) {
  if (state.region === region) return;
  regionChanges++;
  state.region = region;
  state.weather = regions[region].sample;
  state.customIds = null;
  weatherDetails = { status: "sample" };
  if (liveEnabled) refreshWeather(); else render();
}

function stepScene(direction) {
  const options = Object.keys(regions);
  const index = options.indexOf(state.region);
  selectRegion(options[(index + direction + options.length) % options.length]);
}

function renderWeatherSource() {
  const { status, temperature } = weatherDetails;
  const labels = {
    sample: "시연 날씨",
    loading: "실시간 조회 중 · 시연 날씨 표시",
    live: `실시간 날씨${Number.isFinite(temperature) ? ` · ${Math.round(temperature)}°C` : ""}`,
    fallback: "연결 실패 · 시연 날씨",
    saved: "저장 당시 날씨",
  };
  $("intro-source").textContent = labels[status];
  $("filter-source").textContent = labels[status];
  $("map-source").textContent = labels[status];
  $("intro-credit").hidden = status !== "live";
  $("weather-credit").hidden = status !== "live";
  document.querySelectorAll("[data-live]").forEach((button) => {
    button.setAttribute("aria-pressed", String(liveEnabled));
    button.textContent = liveEnabled ? "시연 날씨로" : "◎ 실시간 날씨 · GPS";
  });
}

function sceneForWeather(code, gust) {
  if ([71, 73, 75, 77, 85, 86].includes(code)) return "snow";
  if (code >= 51) return "rain";
  if (gust >= 55) return "wind";
  if (code === 45 || code === 48) return "fog";
  return code <= 1 ? "clear" : "cloud";
}

async function refreshWeather() {
  weatherRequest?.abort();
  const request = new AbortController();
  weatherRequest = request;
  const region = regions[state.region];
  weatherDetails = { status: "loading" };
  render();
  const timeout = setTimeout(() => request.abort(), 8000);
  try {
    const params = new URLSearchParams({
      latitude: region.latitude, longitude: region.longitude,
      current: "weather_code,temperature_2m,wind_gusts_10m,is_day", wind_speed_unit: "kmh", timezone: "Asia/Seoul",
    });
    const response = await fetch(`https://api.open-meteo.com/v1/forecast?${params}`, { signal: request.signal });
    if (!response.ok) throw new Error("Weather request failed");
    const { current } = await response.json();
    if (!Number.isInteger(current?.weather_code)) throw new Error("Weather response missing conditions");
    if (weatherRequest !== request) return;
    const next = sceneForWeather(current.weather_code, current.wind_gusts_10m);
    if (state.mode === "weather" && state.weather !== next) state.customIds = null;
    state.weather = next;
    weatherDetails = { status: "live", temperature: current.temperature_2m, isDay: current.is_day !== 0 };
    render();
  } catch {
    if (weatherRequest !== request) return;
    state.weather = region.sample;
    weatherDetails = { status: "fallback" };
    render();
  } finally {
    clearTimeout(timeout);
  }
}

function stopLiveWeather() {
  liveEnabled = false;
  locationRequest++;
  weatherRequest?.abort();
  weatherRequest = undefined;
}

function toggleLiveWeather() {
  if (liveEnabled) {
    stopLiveWeather();
    state.weather = regions[state.region].sample;
    if (state.mode === "weather") state.customIds = null;
    weatherDetails = { status: "sample" };
    render();
    return;
  }
  liveEnabled = true;
  const sample = regions[state.region].sample;
  if (state.mode === "weather" && state.weather !== sample) state.customIds = null;
  state.weather = sample;
  refreshWeather();
  if (!window.isSecureContext || !navigator.geolocation) return;
  const request = ++locationRequest;
  const selection = regionChanges;
  navigator.geolocation.getCurrentPosition(({ coords }) => {
    if (request !== locationRequest || selection !== regionChanges) return;
    const distances = Object.entries(regions).map(([key, region]) => [key, Math.hypot(
      coords.latitude - region.latitude, (coords.longitude - region.longitude) * .84,
    )]);
    distances.sort((a, b) => a[1] - b[1]);
    const [nearest, distance] = distances[0];
    if (distance <= .31) selectRegion(nearest);
  }, () => {
    if (request === locationRequest) notify("선택한 제주 권역의 날씨를 조회해요.");
  }, { timeout: 5500, maximumAge: 120000 });
}

function addWeatherParticles() {
  const particles = Array.from({ length: 36 }, (_, index) => {
    const particle = document.createElement("i");
    particle.style.cssText = [
      `--x:${(index * 37 + 5) % 100}%`,
      `--y:${(index * 53 + 9) % 100}%`,
      `--length:${16 + index % 12 * 3}px`,
      `--size:${2 + index % 5}px`,
      `--fast:${.7 + index % 7 / 10}s`,
      `--slow:${4 + index % 8 / 2}s`,
      `--delay:-${index * .33}s`,
    ].join(";");
    return particle;
  });
  $("weather-particles").append(...particles);
}

function updateScreen() {
  const next = location.hash === "#select" ? "select" : "intro";
  if (screen === next) return;
  const initial = !screen;
  screen = next;
  $("intro").hidden = next !== "intro";
  $("select").hidden = next !== "select";
  $("back").hidden = next !== "select";
  window.scrollTo({ top: 0, behavior: "instant" });
  if (!initial) $(next === "select" ? "selection-title" : "scene-control").focus({ preventScroll: true });
}

const scene = $("scene-control");
let drag;
let skipPointerClick = false;

scene.addEventListener("pointerdown", (event) => {
  if (event.button !== 0 || !event.isPrimary) return;
  skipPointerClick = false;
  drag = { pointer: event.pointerId, startX: event.clientX, offset: 0 };
  scene.setPointerCapture(event.pointerId);
  $("hero").setAttribute("data-dragging", "");
});
scene.addEventListener("pointermove", (event) => {
  if (event.pointerId !== drag?.pointer) return;
  drag.offset = event.clientX - drag.startX;
  const offset = Math.max(-120, Math.min(120, drag.offset));
  $("hero").style.setProperty("--drag-angle", `${offset * .18}deg`);
  $("hero").style.setProperty("--drag-shift", `${offset * .24}px`);
});
function finishDrag(event) {
  if (event.pointerId !== drag?.pointer) return;
  const { offset } = drag;
  drag = null;
  $("hero").removeAttribute("data-dragging");
  $("hero").style.removeProperty("--drag-angle");
  $("hero").style.removeProperty("--drag-shift");
  if (event.type !== "pointerup" || Math.abs(offset) < 34) return;
  skipPointerClick = true;
  stepScene(offset < 0 ? 1 : -1);
}
scene.addEventListener("pointerup", finishDrag);
scene.addEventListener("pointercancel", finishDrag);
scene.addEventListener("lostpointercapture", finishDrag);
scene.addEventListener("click", (event) => {
  if (!skipPointerClick || !event.detail) stepScene(1);
  skipPointerClick = false;
});
scene.addEventListener("keydown", (event) => {
  if (event.key !== "ArrowLeft" && event.key !== "ArrowRight") return;
  event.preventDefault();
  stepScene(event.key === "ArrowRight" ? 1 : -1);
});

$("open-route").addEventListener("click", () => showRoute($("route").hidden));
$("filter").addEventListener("click", () => $("filters").showModal());
$("close-filters").addEventListener("click", () => $("filters").close());
$("apply-filters").addEventListener("click", () => $("filters").close());
$("spot-options").addEventListener("click", (event) => {
  const button = event.target.closest("button[data-feature]");
  if (!button || (state.mode === "mood" && state.mood === button.dataset.feature)) return;
  state.mode = "mood";
  state.mood = button.dataset.feature;
  state.customIds = null;
  render();
});

document.addEventListener("click", (event) => {
  const button = event.target.closest("button[data-place], button[data-group], button[data-live]");
  if (!button) return;
  const { group, option, place } = button.dataset;
  if (button.hasAttribute("data-live")) { toggleLiveWeather(); return; }
  if (place) { showPlace(place); return; }
  if (group === "region") { selectRegion(option); return; }
  if (group === "stop") {
    const selected = activeRoute.ids;
    if (selected.length === 1 && selected.includes(option)) {
      notify("경유지는 한 곳 이상 선택해 주세요.");
      return;
    }
    state.customIds = selected.includes(option)
      ? selected.filter((id) => id !== option)
      : [...selected, option];
  } else {
    if (state[group] === option) return;
    state[group] = option;
    if (group === "mode" || group === "distance") state.customIds = null;
    if (group === "duration") $("custom").open = option === "custom";
  }
  render();
  if (group === "duration" && option === "custom") showRoute();
});

$("save-route").addEventListener("click", () => {
  const { key, title } = activeRoute;
  const exists = saved.some((route) => route.key === key);
  saved = exists ? saved.filter((route) => route.key !== key) : [...saved, { key, title, selection: { ...state } }];
  writeStorage("jejusai-routes", saved);
  updateSaveButton();
  notify(exists ? "저장을 취소했어요." : "코스를 저장했어요.");
});

$("theme").addEventListener("click", () => {
  theme = theme === "dark" ? "light" : "dark";
  writeStorage("jejusai-theme", theme);
  updateTheme();
});
$("saved").addEventListener("click", showSaved);
$("close-panel").addEventListener("click", () => $("panel").close());

addWeatherParticles();
updateTheme();
render();
updateScreen();
window.addEventListener("hashchange", updateScreen);
const mapObserver = new ResizeObserver(drawMap);
mapObserver.observe($("route-map"));
mapObserver.observe($("weather-map"));
