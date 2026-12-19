// Description: Cairo time helpers. Dates, weekends and schedules all follow Africa/Cairo (BR-04).

export const TIMEZONE = "Africa/Cairo";

// -> Made once: building a formatter is slow, using it is fast
const cairo = new Intl.DateTimeFormat("en-US", {
  timeZone: TIMEZONE, year: "numeric", month: "2-digit", day: "2-digit",
  hour: "2-digit", minute: "2-digit", hourCycle: "h23", weekday: "short",
});
const parts = (d = new Date()) => Object.fromEntries(cairo.formatToParts(d).map((x) => [x.type, x.value]));

// -> "2026-12-05"
export const cairoDate = (d = new Date()) => {
  const p = parts(d);
  return `${p.year}-${p.month}-${p.day}`;
};

// -> { day: "SAT", minutes: 1290 } (minutes since Cairo midnight)
export const cairoNow = (d = new Date()) => {
  const p = parts(d);
  return { day: p.weekday.toUpperCase(), minutes: Number(p.hour) * 60 + Number(p.minute) };
};

// -> Friday and Saturday are the weekend in Egypt
export const isWeekend = (d = new Date()) => ["FRI", "SAT"].includes(cairoNow(d).day);

const toMin = (hhmm) => {
  const [h, m] = hhmm.split(":").map(Number);
  return h * 60 + m;
};

const DAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];

// -> When a schedule that is active now ends (the next time the clock says its end)
export const scheduleEndsAt = (s, d = new Date()) => {
  const left = (toMin(s.end) - cairoNow(d).minutes + 24 * 60) % (24 * 60);
  return new Date(Math.floor(d.getTime() / 60_000) * 60_000 + left * 60_000);
};

// -> Is this schedule locking the phone right now? Handles schedules that cross midnight (21:00 → 07:00).
export const scheduleActiveNow = (s, d = new Date()) => {
  const { day, minutes } = cairoNow(d);
  const start = toMin(s.start), end = toMin(s.end);
  if (start < end) return s.days.includes(day) && minutes >= start && minutes < end;
  const yesterday = DAYS[(DAYS.indexOf(day) + 6) % 7];
  return (s.days.includes(day) && minutes >= start) || (s.days.includes(yesterday) && minutes < end);
};
