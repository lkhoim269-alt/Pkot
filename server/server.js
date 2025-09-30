// server.js – Backend cho “Chỉ đường né ngập & kẹt” (ESM, Node >=18 có fetch)
import express from 'express';
import cors from 'cors';
import morgan from 'morgan';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import dotenv from 'dotenv';
import { customAlphabet } from 'nanoid';

dotenv.config();

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const app = express();
const PORT = process.env.PORT || 4000;

// --------- Middlewares ----------
app.use(cors());
app.use(express.json());
app.use(morgan('dev'));

// --------- Data files ----------
const DATA_DIR = path.join(__dirname, 'data');
const FLOOD_FILE = path.join(DATA_DIR, 'flood_reports.json');
const SEGMENTS_FILE = path.join(DATA_DIR, 'risk_segments.json');

if (!fs.existsSync(DATA_DIR)) fs.mkdirSync(DATA_DIR, { recursive: true });
if (!fs.existsSync(FLOOD_FILE)) fs.writeFileSync(FLOOD_FILE, '[]');
if (!fs.existsSync(SEGMENTS_FILE)) fs.writeFileSync(SEGMENTS_FILE, '[]');

const nanoid = customAlphabet('0123456789abcdefghijklmnopqrstuvwxyz', 8);

// ======= Utils =======
const toRad = d => d * Math.PI / 180;
function haversine(lat1, lon1, lat2, lon2) {
  const R = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a = Math.sin(dLat/2)**2 + Math.cos(toRad(lat1))*Math.cos(toRad(lat2))*Math.sin(dLon/2)**2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}
function distPointToSegmentMeters(p, a, b) {
  // p=[lat,lng], a=[lat,lng], b=[lat,lng]
  const toXY = ([lat, lng]) => [toRad(lng)*Math.cos(toRad(lat)), toRad(lat)];
  const P = toXY(p), A = toXY(a), B = toXY(b);
  const APx = P[0]-A[0], APy = P[1]-A[1];
  const ABx = B[0]-A[0], ABy = B[1]-A[1];
  const ab2 = ABx*ABx + ABy*ABy || 1e-12;
  let t = (APx*ABx + APy*ABy) / ab2;
  t = Math.max(0, Math.min(1, t));
  const proj = [A[0] + t*ABx, A[1] + t*ABy];
  // back to lat/lng approx
  const projLL = [proj[1] * 180/Math.PI, proj[0] * 180/Math.PI / Math.cos(proj[1])];
  return haversine(p[0], p[1], projLL[0], projLL[1]);
}
function isInRushWindow(date, rushWindows=[]) {
  if (!rushWindows || !rushWindows.length) return false;
  const dow = ((date.getDay()+6)%7)+1; // 1..7 (Mon..Sun)
  const hh = date.getHours(), mm = date.getMinutes();
  const cur = hh*60 + mm;
  for (const w of rushWindows) {
    if (!w.days?.includes(dow)) continue;
    const [sh, sm] = (w.start||'00:00').split(':').map(Number);
    const [eh, em] = (w.end||'23:59').split(':').map(Number);
    const s = sh*60 + sm, e = eh*60 + em;
    if (cur>=s && cur<=e) return true;
  }
  return false;
}
function decodePolyline(str) {
  // Google Encoded Polyline Algorithm Format -> [[lat,lng],...]
  let index=0, lat=0, lng=0, coordinates=[];
  while (index < str.length) {
    let b, shift=0, result=0;
    do { b=str.charCodeAt(index++)-63; result|=(b&0x1f)<<shift; shift+=5; } while(b>=0x20);
    const dlat=((result&1)?~(result>>1):(result>>1)); lat+=dlat;
    shift=0; result=0;
    do { b=str.charCodeAt(index++)-63; result|=(b&0x1f)<<shift; shift+=5; } while(b>=0x20);
    const dlng=((result&1)?~(result>>1):(result>>1)); lng+=dlng;
    coordinates.push([lat*1e-5, lng*1e-5]);
  }
  return coordinates;
}
function loadSegments() {
  try { return JSON.parse(fs.readFileSync(SEGMENTS_FILE,'utf8')); }
  catch { return []; }
}
function readFloods(){ return JSON.parse(fs.readFileSync(FLOOD_FILE,'utf8')); }
function writeFloods(list){ fs.writeFileSync(FLOOD_FILE, JSON.stringify(list,null,2)); }

// ======= Weather (OpenWeather -> fallback Open-Meteo) =======
async function getRainFactor(lat, lng) {
  const key = process.env.OPENWEATHER_KEY;
  // Try OpenWeather
  if (key) {
    try {
      const u = `https://api.openweathermap.org/data/2.5/weather?lat=${lat}&lon=${lng}&appid=${key}&units=metric&lang=vi`;
      const r = await fetch(u);
      const j = await r.json();
      if (r.status === 200 && (!j.cod || j.cod===200)) {
        const rain1h = j?.rain?.['1h'] ?? 0;
        return Math.min(1, Number(rain1h)/10);
      }
    } catch {}
  }
  // Fallback Open-Meteo (no key)
  try {
    const u = `https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lng}&hourly=precipitation&current_weather=true&timezone=auto`;
    const r = await fetch(u);
    const j = await r.json();
    let rain1h = 0;
    if (j?.hourly?.time && j?.hourly?.precipitation) {
      const tNow = j?.current_weather?.time;
      const idx = j.hourly.time.indexOf(tNow);
      if (idx >= 0) rain1h = Number(j.hourly.precipitation[idx]) || 0;
    }
    return Math.min(1, Number(rain1h)/10);
  } catch { return 0; }
}

// ======= API =======

// Health
app.get('/api/health', (req,res)=> res.json({ok:true}));

// Floods
app.get('/api/floods', (req,res)=> res.json({items: readFloods()}));
app.post('/api/floods', (req,res)=>{
  const { lat,lng,severity,depth_cm,photo_url } = req.body||{};
  if (lat==null || lng==null || severity==null) return res.status(400).json({error:'lat,lng,severity required'});
  const list = readFloods();
  list.push({ id: customAlphabet('0123456789abcdefghijklmnopqrstuvwxyz',8)(), lat:+lat, lng:+lng,
              severity: Math.max(0,Math.min(1,+severity)), depth_cm: depth_cm?+depth_cm:undefined,
              photo_url, ts: new Date().toISOString() });
  writeFloods(list);
  res.status(201).json({ok:true});
});

// Weather (public)
app.get('/api/weather', async (req,res)=>{
  try {
    const { lat, lng, debug } = req.query;
    if (!lat || !lng) return res.status(400).json({error:'lat,lng required'});
    const key = process.env.OPENWEATHER_KEY;
    // Try OWM first
    if (key) {
      const url = `https://api.openweathermap.org/data/2.5/weather?lat=${lat}&lon=${lng}&appid=${key}&units=metric&lang=vi`;
      const r = await fetch(url);
      const j = await r.json();
      if (r.status === 200 && (!j.cod || j.cod===200)) {
        const rain1h = j?.rain?.['1h'] ?? 0;
        const rainFactor = Math.min(1, Number(rain1h)/10);
        return res.json({
          provider:'openweather',
          city: j?.name, temp: j?.main?.temp, weather: j?.weather?.[0]?.description,
          humidity: j?.main?.humidity, wind: j?.wind?.speed, rain1h, rainFactor,
          ...(debug==='1'?{raw:j}:{})
        });
      }
    }
    // fallback open-meteo
    const u = `https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lng}&hourly=precipitation&current_weather=true&timezone=auto`;
    const r2 = await fetch(u);
    const j2 = await r2.json();
    let rain1h = 0;
    if (j2?.hourly?.time && j2?.hourly?.precipitation) {
      const tNow = j2?.current_weather?.time;
      const idx = j2.hourly.time.indexOf(tNow);
      if (idx >= 0) rain1h = Number(j2.hourly.precipitation[idx]) || 0;
    }
    const rainFactor = Math.min(1, Number(rain1h)/10);
    return res.json({
      provider:'open-meteo',
      city: undefined, temp: j2?.current_weather?.temperature, weather: `Gió ${j2?.current_weather?.windspeed} km/h`,
      humidity: undefined, wind: j2?.current_weather?.windspeed, rain1h, rainFactor,
      ...(debug==='1'?{raw:j2}:{})
    });
  } catch(e){ res.status(500).json({error:String(e)}); }
});

// Route-safe: Google Directions + chấm điểm né rủi ro
app.get('/api/route-safe', async (req,res)=>{
  try{
    const { o_lat, o_lng, d_lat, d_lng } = req.query;
    if (!o_lat || !o_lng || !d_lat || !d_lng) return res.status(400).json({error:'o_lat,o_lng,d_lat,d_lng required'});
    const GKEY = process.env.GOOGLE_MAPS_KEY;
    if (!GKEY) return res.status(500).json({error:'GOOGLE_MAPS_KEY missing in .env'});

    const origin = `${o_lat},${o_lng}`, dest = `${d_lat},${d_lng}`;
    const dirUrl = `https://maps.googleapis.com/maps/api/directions/json?origin=${origin}&destination=${dest}&alternatives=true&mode=driving&language=vi&key=${GKEY}`;
    const dirRes = await fetch(dirUrl);
    const dir = await dirRes.json();
    if (dir.status !== 'OK') return res.status(500).json({error:'directions failed', raw:dir});

    const segments = loadSegments();                // risk DB
    const rainFactor = await getRainFactor(+o_lat, +o_lng);  // 0..1

    let best = null, bestCost = 1e12;
    for (const route of dir.routes) {
      const line = decodePolyline(route.overview_polyline.points); // [[lat,lng]...]
      // distance & duration
      const distKm = route.legs.reduce((s,l)=> s + l.distance.value, 0)/1000;
      const durMin = route.legs.reduce((s,l)=> s + l.duration.value, 0)/60;

      // risk score
      const risk = scoreRouteRisk(line, segments, rainFactor); // 0..1
      const alpha = 0.01, beta = 5.0;
      const cost = distKm + alpha*durMin + beta*risk;
      if (cost < bestCost) {
        bestCost = cost;
        best = { provider: 'google', distKm, durMin, risk, cost, polyline: line };
      }
    }
    if (!best) return res.status(500).json({error:'no route'});
    return res.json(best);
  }catch(e){ res.status(500).json({error:String(e)}); }
});

function scoreRouteRisk(polyPts, segments, rainFactor) {
  if (!polyPts.length || !segments.length) return 0;
  const now = new Date();
  let acc = 0, n = 0;
  // lấy mỗi 5 điểm để nhẹ CPU
  for (let i=0; i<polyPts.length; i+=5) {
    const p = polyPts[i];
    const s = nearestSegmentRisk(p, segments, now, rainFactor); // 0..1
    acc += s; n++;
  }
  return n ? acc/n : 0;
}
function nearestSegmentRisk(p, segments, now, rainFactor) {
  let bestRisk = 0;
  for (const seg of segments) {
    // duyệt các đoạn con
    for (let i=0;i<seg.polyline.length-1;i++){
      const a = seg.polyline[i], b = seg.polyline[i+1];
      const d = distPointToSegmentMeters(p, a, b);
      if (d <= 30) { // trong bán kính 30m coi như đi dọc theo segment
        const jamActive = seg.risk_type?.includes('jam') && isInRushWindow(now, seg.rush_windows) ? 1 : 0;
        const floodActive = seg.risk_type?.includes('flood') ? (seg.severity||0) : 0;
        const riskPoint = 0.4*jamActive + 0.6*(floodActive*rainFactor); // trọng số: flood ưu tiên hơn
        if (riskPoint > bestRisk) bestRisk = riskPoint;
      }
    }
  }
  return bestRisk; // 0..1
}

// -------- Start server --------
app.listen(PORT, ()=> {
  console.log(`🌍 API running on http://localhost:${PORT}`);
});
