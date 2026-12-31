import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const DAILY_SLOTS = ["10:00", "10:30", "14:00", "14:30"];
const HORIZON_DAYS = 3;

const SORT_COLUMNS: Record<string, string> = {
  id: "id",
  name: "name",
  specialty: "specialty",
  fee: "consultation_fee",
  consultationFee: "consultation_fee",
  experienceYears: "experience_years",
};

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Accept, Authorization, apikey",
  "Access-Control-Expose-Headers": "X-Total-Count, X-Total-Pages, X-Page, X-Size, Location",
};

function jsonResponse(body: unknown, status = 200, extraHeaders: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      ...CORS_HEADERS,
      ...extraHeaders,
    },
  });
}

function errorResponse(status: number, error: string, message: string, fieldErrors?: Record<string, string>): Response {
  const payload: Record<string, unknown> = {
    timestamp: new Date().toISOString().slice(0, 19),
    status,
    error,
    message,
  };
  if (fieldErrors && Object.keys(fieldErrors).length > 0) {
    payload.fieldErrors = fieldErrors;
  }
  return jsonResponse(payload, status);
}

function toDoctorSummary(row: Record<string, unknown>) {
  return {
    id: Number(row.id),
    name: row.name,
    specialty: row.specialty,
    fee: Number(row.consultation_fee),
    experienceYears: Number(row.experience_years),
    acceptsBookings: Boolean(row.accepts_bookings),
  };
}

function formatDateIso(d: Date): string {
  return d.toISOString().slice(0, 10);
}

function addDays(base: Date, days: number): Date {
  const next = new Date(base.getTime());
  next.setUTCDate(next.getUTCDate() + days);
  return next;
}

function normalizeRoutePath(pathname: string): string {
  let clean = pathname;
  const marker = "/bookmydoc-api";
  const idx = clean.indexOf(marker);
  if (idx >= 0) {
    clean = clean.slice(idx + marker.length);
  }
  if (!clean.startsWith("/")) {
    clean = "/" + clean;
  }
  return clean.length > 1 && clean.endsWith("/") ? clean.slice(0, -1) : clean;
}

function buildSlots(
  dates: string[],
  bookedRows: Array<{ appointment_time: string }>,
  freeOnly: boolean,
) {
  const bookedSet = new Set<string>();
  const slotMap = new Map<string, { date: string; time: string; appointmentTime: string; booked: boolean }>();

  for (const row of bookedRows) {
    const iso = String(row.appointment_time).slice(0, 19).replace(" ", "T");
    bookedSet.add(iso);
    if (!freeOnly) {
      slotMap.set(iso, {
        date: iso.slice(0, 10),
        time: iso.slice(11, 16),
        appointmentTime: iso,
        booked: true,
      });
    }
  }

  for (const date of dates) {
    for (const time of DAILY_SLOTS) {
      const iso = `${date}T${time}:00`;
      const isBooked = bookedSet.has(iso);
      if (freeOnly && isBooked) continue;
      slotMap.set(iso, { date, time, appointmentTime: iso, booked: isBooked });
    }
  }

  return Array.from(slotMap.values()).sort((a, b) => a.appointmentTime.localeCompare(b.appointmentTime));
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const supabase = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const url = new URL(req.url);
  const path = normalizeRoutePath(url.pathname);

  try {
    if (req.method === "GET" && (path === "/" || path === "/health" || path === "/actuator/health")) {
      return jsonResponse({ status: "UP" });
    }

    if (req.method === "GET" && path === "/doctors/stats") {
      const { data: doctors, error: docErr } = await supabase
        .from("doctors")
        .select("id, name, specialty")
        .order("id", { ascending: true });
      if (docErr) throw docErr;

      const { data: booked, error: apptErr } = await supabase
        .from("appointments")
        .select("doctor_id")
        .eq("status", "BOOKED");
      if (apptErr) throw apptErr;

      const counts = new Map<number, number>();
      for (const row of booked ?? []) {
        const docId = Number(row.doctor_id);
        counts.set(docId, (counts.get(docId) ?? 0) + 1);
      }

      const stats = (doctors ?? [])
        .map((d) => ({
          doctorId: Number(d.id),
          doctorName: d.name,
          specialty: d.specialty,
          bookedAppointments: counts.get(Number(d.id)) ?? 0,
        }))
        .sort((a, b) => b.bookedAppointments - a.bookedAppointments || a.doctorId - b.doctorId);

      return jsonResponse(stats);
    }

    if (req.method === "GET" && path === "/doctors") {
      const specialty = url.searchParams.get("specialty")?.trim() ?? "";
      const page = Number(url.searchParams.get("page") ?? "0");
      const rawSize = Number(url.searchParams.get("size") ?? "50");
      const sortBy = url.searchParams.get("sortBy")?.trim() ?? "id";
      const sortDir = url.searchParams.get("sortDir")?.trim().toLowerCase() === "desc" ? false : true;

      if (!Number.isInteger(page) || page < 0) {
        return errorResponse(400, "Bad Request", "page must be >= 0");
      }
      const sortCol = SORT_COLUMNS[sortBy];
      if (!sortCol) {
        return errorResponse(400, "Bad Request", "Unsupported sortBy field");
      }

      const size = Math.min(Math.max(Number.isFinite(rawSize) ? rawSize : 50, 1), 100);
      const from = page * size;
      const to = from + size - 1;

      let query = supabase
        .from("doctors")
        .select("id, name, specialty, consultation_fee, experience_years, accepts_bookings", { count: "exact" });

      if (specialty.length > 0) {
        query = query.ilike("specialty", specialty);
      }

      query = query.order(sortCol, { ascending: sortDir }).order("id", { ascending: true }).range(from, to);

      const { data, count, error } = await query;
      if (error) throw error;

      const total = count ?? 0;
      const totalPages = Math.ceil(total / size);
      return jsonResponse((data ?? []).map(toDoctorSummary), 200, {
        "X-Total-Count": String(total),
        "X-Total-Pages": String(totalPages),
        "X-Page": String(page),
        "X-Size": String(size),
      });
    }

    const availMatch = path.match(/^\/doctors\/(\d+)\/availability$/);
    if (req.method === "GET" && availMatch) {
      const doctorId = Number(availMatch[1]);
      const dateParam = url.searchParams.get("date")?.trim() ?? "";
      if (!/^\d{4}-\d{2}-\d{2}$/.test(dateParam)) {
        return errorResponse(400, "Bad Request", "date query parameter (YYYY-MM-DD) is required");
      }
      const today = formatDateIso(new Date());
      if (dateParam < today) {
        return errorResponse(400, "Bad Request", "Availability date must not be in the past");
      }

      const { data: doctor, error: docErr } = await supabase
        .from("doctors")
        .select("id, accepts_bookings")
        .eq("id", doctorId)
        .maybeSingle();
      if (docErr) throw docErr;
      if (!doctor) {
        return errorResponse(404, "Not Found", `Doctor not found with id: ${doctorId}`);
      }

      if (!doctor.accepts_bookings) {
        return jsonResponse({ doctorId, date: dateParam, slots: [] });
      }

      const { data: booked, error: apptErr } = await supabase
        .from("appointments")
        .select("appointment_time")
        .eq("doctor_id", doctorId)
        .eq("status", "BOOKED")
        .gte("appointment_time", `${dateParam}T00:00:00`)
        .lte("appointment_time", `${dateParam}T23:59:59`);
      if (apptErr) throw apptErr;

      return jsonResponse({
        doctorId,
        date: dateParam,
        slots: buildSlots([dateParam], booked ?? [], true),
      });
    }

    const docMatch = path.match(/^\/doctors\/(\d+)$/);
    if (req.method === "GET" && docMatch) {
      const doctorId = Number(docMatch[1]);
      const { data: doctor, error: docErr } = await supabase
        .from("doctors")
        .select("id, name, specialty, consultation_fee, experience_years, accepts_bookings")
        .eq("id", doctorId)
        .maybeSingle();
      if (docErr) throw docErr;
      if (!doctor) {
        return errorResponse(404, "Not Found", `Doctor not found with id: ${doctorId}`);
      }

      if (!doctor.accepts_bookings) {
        return jsonResponse({ ...toDoctorSummary(doctor), slots: [] });
      }

      const now = new Date();
      const dates: string[] = [];
      for (let i = 1; i <= HORIZON_DAYS; i++) {
        dates.push(formatDateIso(addDays(now, i)));
      }
      const startIso = `${dates[0]}T00:00:00`;
      const endIso = `${dates[dates.length - 1]}T23:59:59`;

      const { data: booked, error: apptErr } = await supabase
        .from("appointments")
        .select("appointment_time")
        .eq("doctor_id", doctorId)
        .eq("status", "BOOKED")
        .gte("appointment_time", startIso)
        .lte("appointment_time", endIso);
      if (apptErr) throw apptErr;

      return jsonResponse({
        ...toDoctorSummary(doctor),
        slots: buildSlots(dates, booked ?? [], false),
      });
    }

    if (req.method === "POST" && path === "/appointments") {
      let body: Record<string, unknown>;
      try {
        body = await req.json();
      } catch {
        return errorResponse(400, "Bad Request", "Invalid JSON request body");
      }

      const doctorId = Number(body.doctorId);
      const patientId = body.patientId != null ? Number(body.patientId) : null;
      const patientName = typeof body.patientName === "string" ? body.patientName.trim() : null;
      const patientPhone = typeof body.patientPhone === "string" ? body.patientPhone.trim() : null;
      const appointmentTime = typeof body.appointmentTime === "string" ? body.appointmentTime.trim() : "";
      const reason = typeof body.reason === "string" ? body.reason.trim() : null;

      const fieldErrors: Record<string, string> = {};
      if (!Number.isInteger(doctorId) || doctorId <= 0) fieldErrors.doctorId = "doctorId is required";
      if (!appointmentTime) fieldErrors.appointmentTime = "appointmentTime is required";
      if (patientPhone && !/^\d{10}$/.test(patientPhone)) {
        fieldErrors.patientPhone = "patientPhone must be exactly 10 digits";
      }
      if (reason && reason.length > 500) {
        fieldErrors.reason = "reason must be at most 500 characters";
      }
      if (Object.keys(fieldErrors).length > 0) {
        return errorResponse(400, "Bad Request", Object.values(fieldErrors).join("; "), fieldErrors);
      }

      const { data, error } = await supabase.rpc("book_appointment_atomic", {
        p_doctor_id: doctorId,
        p_patient_id: patientId,
        p_patient_name: patientName,
        p_patient_phone: patientPhone,
        p_appointment_time: appointmentTime,
        p_reason: reason,
      });

      if (error) {
        if (error.code === "P0003" || error.code === "23505") {
          return errorResponse(409, "Conflict", error.message || "Doctor already has an appointment at this time");
        }
        if (error.code === "P0002") {
          return errorResponse(404, "Not Found", error.message);
        }
        if (error.code === "P0001" || error.code === "22007") {
          return errorResponse(400, "Bad Request", error.message || "Invalid booking input");
        }
        throw error;
      }

      const created = data as Record<string, unknown>;
      return jsonResponse(created, 201, { Location: `/appointments/${created.id}` });
    }

    if (req.method === "GET" && path === "/appointments") {
      const patientIdParam = url.searchParams.get("patientId");
      const phoneParam = url.searchParams.get("phone")?.trim() ?? "";

      if (!patientIdParam && !phoneParam) {
        return errorResponse(400, "Bad Request", "Either patientId or phone query parameter is required");
      }

      let targetPatientId: number | null = null;
      if (patientIdParam) {
        const pid = Number(patientIdParam);
        if (!Number.isInteger(pid) || pid <= 0) {
          return errorResponse(400, "Bad Request", "patientId must be a positive integer");
        }
        const { data: p, error: pErr } = await supabase.from("patients").select("id").eq("id", pid).maybeSingle();
        if (pErr) throw pErr;
        if (!p) {
          return errorResponse(404, "Not Found", `Patient not found with id: ${pid}`);
        }
        targetPatientId = pid;
      } else {
        if (!/^\d{10}$/.test(phoneParam)) {
          return errorResponse(400, "Bad Request", "phone must be exactly 10 digits");
        }
        const { data: p, error: pErr } = await supabase.from("patients").select("id").eq("phone", phoneParam).maybeSingle();
        if (pErr) throw pErr;
        if (!p) {
          return jsonResponse([]);
        }
        targetPatientId = Number(p.id);
      }

      const { data: rows, error } = await supabase
        .from("appointments")
        .select("id, appointment_time, status, reason, created_at, doctors(id, name, specialty, consultation_fee), patients(id, name, phone)")
        .eq("patient_id", targetPatientId)
        .order("appointment_time", { ascending: false });
      if (error) throw error;

      const mapped = (rows ?? []).map((r: Record<string, unknown>) => {
        const doc = r.doctors as Record<string, unknown>;
        const pat = r.patients as Record<string, unknown>;
        return {
          id: Number(r.id),
          doctorId: Number(doc.id),
          doctorName: doc.name,
          doctorSpecialty: doc.specialty,
          fee: Number(doc.consultation_fee),
          patientId: Number(pat.id),
          patientName: pat.name,
          patientPhone: pat.phone,
          appointmentTime: String(r.appointment_time).slice(0, 19).replace(" ", "T"),
          status: r.status,
          reason: r.reason,
          createdAt: r.created_at,
        };
      });
      return jsonResponse(mapped);
    }

    const delMatch = path.match(/^\/appointments\/(\d+)$/);
    if (req.method === "DELETE" && delMatch) {
      const appointmentId = Number(delMatch[1]);
      const { data: existing, error: fetchErr } = await supabase
        .from("appointments")
        .select("id")
        .eq("id", appointmentId)
        .maybeSingle();
      if (fetchErr) throw fetchErr;
      if (!existing) {
        return errorResponse(404, "Not Found", `Appointment not found with id: ${appointmentId}`);
      }

      const { data: updated, error: updErr } = await supabase
        .from("appointments")
        .update({ status: "CANCELLED" })
        .eq("id", appointmentId)
        .select("id, appointment_time, status, reason, created_at, doctors(id, name, specialty, consultation_fee), patients(id, name, phone)")
        .single();
      if (updErr) throw updErr;

      const doc = updated.doctors as Record<string, unknown>;
      const pat = updated.patients as Record<string, unknown>;
      return jsonResponse({
        id: Number(updated.id),
        doctorId: Number(doc.id),
        doctorName: doc.name,
        doctorSpecialty: doc.specialty,
        fee: Number(doc.consultation_fee),
        patientId: Number(pat.id),
        patientName: pat.name,
        patientPhone: pat.phone,
        appointmentTime: String(updated.appointment_time).slice(0, 19).replace(" ", "T"),
        status: updated.status,
        reason: updated.reason,
        createdAt: updated.created_at,
      });
    }

    return errorResponse(404, "Not Found", "Endpoint not found");
  } catch (err) {
    console.error("Unhandled edge function error:", err);
    return errorResponse(500, "Internal Server Error", "An unexpected error occurred");
  }
});
