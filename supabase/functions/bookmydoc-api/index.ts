import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient, type SupabaseClient } from "jsr:@supabase/supabase-js@2";

const DAILY_SLOTS = ["10:00", "10:30", "14:00", "14:30"];
const HORIZON_DAYS = 3;
const RECOVERY_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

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

class HttpError extends Error {
  constructor(
    public readonly status: number,
    public readonly errorTitle: string,
    message: string,
    public readonly fieldErrors?: Record<string, string>,
  ) {
    super(message);
  }
}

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

function phoneToAuthEmail(phone: string): string {
  return `${phone}@patients.bookmydoc.local`;
}

function generateRecoveryCode(): string {
  const bytes = new Uint8Array(8);
  crypto.getRandomValues(bytes);
  let out = "";
  for (let i = 0; i < bytes.length; i++) {
    out += RECOVERY_ALPHABET[bytes[i] % RECOVERY_ALPHABET.length];
  }
  return out;
}

async function sha256Hex(value: string): Promise<string> {
  const encoded = new TextEncoder().encode(value.trim().toUpperCase());
  const digest = await crypto.subtle.digest("SHA-256", encoded);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function constantTimeEquals(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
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

async function requireAuthenticatedPatient(
  req: Request,
  supabase: SupabaseClient,
): Promise<{ id: number; name: string; phone: string; authUserId: string }> {
  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) {
    throw new HttpError(401, "Unauthorized", "Please sign in to access appointments");
  }
  const token = authHeader.slice(7).trim();
  if (!token) {
    throw new HttpError(401, "Unauthorized", "Please sign in to access appointments");
  }

  const { data: userData, error: authErr } = await supabase.auth.getUser(token);
  if (authErr || !userData?.user) {
    throw new HttpError(401, "Unauthorized", "Invalid or expired session. Please sign in again.");
  }

  const { data: patient, error: patErr } = await supabase
    .from("patients")
    .select("id, name, phone, auth_user_id")
    .eq("auth_user_id", userData.user.id)
    .maybeSingle();
  if (patErr) throw patErr;
  if (!patient) {
    throw new HttpError(401, "Unauthorized", "Patient profile not found for this session");
  }

  return {
    id: Number(patient.id),
    name: String(patient.name),
    phone: String(patient.phone),
    authUserId: String(patient.auth_user_id),
  };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? serviceKey;

  const supabase = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const authClient = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const url = new URL(req.url);
  const path = normalizeRoutePath(url.pathname);

  try {
    if (req.method === "GET" && (path === "/" || path === "/health" || path === "/actuator/health")) {
      return jsonResponse({ status: "UP" });
    }

    if (req.method === "POST" && path === "/auth/register") {
      let body: Record<string, unknown>;
      try {
        body = await req.json();
      } catch {
        return errorResponse(400, "Bad Request", "Invalid JSON request body");
      }

      const name = typeof body.name === "string" ? body.name.trim() : "";
      const phone = typeof body.phone === "string" ? body.phone.trim() : "";
      const password = typeof body.password === "string" ? body.password : "";

      const fieldErrors: Record<string, string> = {};
      if (name.length < 2 || name.length > 120) fieldErrors.name = "Name must be between 2 and 120 characters";
      if (!/^\d{10}$/.test(phone)) fieldErrors.phone = "Phone must be exactly 10 digits";
      if (password.length < 6 || password.length > 128) fieldErrors.password = "Password must be 6 to 128 characters";
      if (Object.keys(fieldErrors).length > 0) {
        return errorResponse(400, "Bad Request", Object.values(fieldErrors).join("; "), fieldErrors);
      }

      const { data: existingPatient, error: checkErr } = await supabase
        .from("patients")
        .select("id")
        .eq("phone", phone)
        .maybeSingle();
      if (checkErr) throw checkErr;
      if (existingPatient) {
        return errorResponse(409, "Conflict", "An account with this phone number already exists. Please sign in.");
      }

      const recoveryCode = generateRecoveryCode();
      const recoveryCodeHash = await sha256Hex(recoveryCode);
      const authEmail = phoneToAuthEmail(phone);

      const { data: createdAuth, error: createAuthErr } = await supabase.auth.admin.createUser({
        email: authEmail,
        password,
        email_confirm: true,
        user_metadata: { name, phone },
      });
      if (createAuthErr || !createdAuth?.user) {
        const msg = createAuthErr?.message ?? "Could not create account";
        if (msg.toLowerCase().includes("already")) {
          return errorResponse(409, "Conflict", "An account with this phone number already exists. Please sign in.");
        }
        throw createAuthErr ?? new Error(msg);
      }

      const { data: insertedPatient, error: insertPatErr } = await supabase
        .from("patients")
        .insert({ name, phone, auth_user_id: createdAuth.user.id, recovery_code_hash: recoveryCodeHash })
        .select("id, name, phone")
        .single();
      if (insertPatErr) {
        await supabase.auth.admin.deleteUser(createdAuth.user.id);
        throw insertPatErr;
      }

      const { data: signInData, error: signInErr } = await authClient.auth.signInWithPassword({
        email: authEmail,
        password,
      });
      if (signInErr || !signInData.session) {
        throw signInErr ?? new Error("Account created but login failed");
      }

      return jsonResponse(
        {
          token: signInData.session.access_token,
          patient: {
            id: Number(insertedPatient.id),
            name: insertedPatient.name,
            phone: insertedPatient.phone,
          },
          recoveryCode,
        },
        201,
      );
    }

    if (req.method === "POST" && path === "/auth/login") {
      let body: Record<string, unknown>;
      try {
        body = await req.json();
      } catch {
        return errorResponse(400, "Bad Request", "Invalid JSON request body");
      }

      const phone = typeof body.phone === "string" ? body.phone.trim() : "";
      const password = typeof body.password === "string" ? body.password : "";
      if (!/^\d{10}$/.test(phone) || !password) {
        return errorResponse(400, "Bad Request", "Valid 10-digit phone and password are required");
      }

      const { data: signInData, error: signInErr } = await authClient.auth.signInWithPassword({
        email: phoneToAuthEmail(phone),
        password,
      });
      if (signInErr || !signInData?.session || !signInData.user) {
        return errorResponse(401, "Unauthorized", "Invalid phone number or password");
      }

      const { data: patient, error: patErr } = await supabase
        .from("patients")
        .select("id, name, phone")
        .eq("auth_user_id", signInData.user.id)
        .maybeSingle();
      if (patErr) throw patErr;
      if (!patient) {
        return errorResponse(401, "Unauthorized", "Invalid phone number or password");
      }

      return jsonResponse({
        token: signInData.session.access_token,
        patient: {
          id: Number(patient.id),
          name: patient.name,
          phone: patient.phone,
        },
      });
    }

    if (req.method === "POST" && path === "/auth/forgot-password") {
      let body: Record<string, unknown>;
      try {
        body = await req.json();
      } catch {
        return errorResponse(400, "Bad Request", "Invalid JSON request body");
      }

      const phone = typeof body.phone === "string" ? body.phone.trim() : "";
      const recoveryCode = typeof body.recoveryCode === "string" ? body.recoveryCode.trim().toUpperCase() : "";
      const newPassword = typeof body.newPassword === "string" ? body.newPassword : "";

      if (!/^\d{10}$/.test(phone)) {
        return errorResponse(400, "Bad Request", "phone must be exactly 10 digits");
      }
      if (!recoveryCode) {
        return errorResponse(400, "Bad Request", "Recovery code is required");
      }
      if (newPassword.length < 6 || newPassword.length > 128) {
        return errorResponse(400, "Bad Request", "New password must be 6 to 128 characters");
      }

      const { data: patient, error: patErr } = await supabase
        .from("patients")
        .select("id, name, phone, auth_user_id, recovery_code_hash")
        .eq("phone", phone)
        .maybeSingle();
      if (patErr) throw patErr;
      if (!patient || !patient.recovery_code_hash) {
        return errorResponse(401, "Unauthorized", "Invalid phone number or recovery code");
      }

      const providedHash = await sha256Hex(recoveryCode);
      if (!constantTimeEquals(providedHash, String(patient.recovery_code_hash))) {
        return errorResponse(401, "Unauthorized", "Invalid phone number or recovery code");
      }

      let authUserId = patient.auth_user_id as string | null;
      if (!authUserId) {
        const { data: createdAuth, error: createErr } = await supabase.auth.admin.createUser({
          email: phoneToAuthEmail(phone),
          password: newPassword,
          email_confirm: true,
          user_metadata: { name: patient.name, phone },
        });
        if (createErr || !createdAuth?.user) {
          throw createErr ?? new Error("Failed to provision auth user");
        }
        authUserId = createdAuth.user.id;
      } else {
        const { error: updAuthErr } = await supabase.auth.admin.updateUserById(authUserId, {
          password: newPassword,
        });
        if (updAuthErr) throw updAuthErr;
      }

      const nextRecoveryCode = generateRecoveryCode();
      const nextRecoveryHash = await sha256Hex(nextRecoveryCode);
      const { error: updPatErr } = await supabase
        .from("patients")
        .update({ auth_user_id: authUserId, recovery_code_hash: nextRecoveryHash })
        .eq("id", patient.id);
      if (updPatErr) throw updPatErr;

      return jsonResponse({
        message: "Password updated successfully. Please save your new recovery code.",
        recoveryCode: nextRecoveryCode,
      });
    }

    if (req.method === "POST" && path === "/auth/change-password") {
      const authPatient = await requireAuthenticatedPatient(req, supabase);
      let body: Record<string, unknown>;
      try {
        body = await req.json();
      } catch {
        return errorResponse(400, "Bad Request", "Invalid JSON request body");
      }

      const currentPassword = typeof body.currentPassword === "string" ? body.currentPassword : "";
      const newPassword = typeof body.newPassword === "string" ? body.newPassword : "";
      if (!currentPassword || newPassword.length < 6 || newPassword.length > 128) {
        return errorResponse(400, "Bad Request", "Current password and new password (6-128 chars) are required");
      }

      const { error: verifyErr } = await authClient.auth.signInWithPassword({
        email: phoneToAuthEmail(authPatient.phone),
        password: currentPassword,
      });
      if (verifyErr) {
        return errorResponse(401, "Unauthorized", "Current password is incorrect");
      }

      const { error: updErr } = await supabase.auth.admin.updateUserById(authPatient.authUserId, {
        password: newPassword,
      });
      if (updErr) throw updErr;

      return jsonResponse({ message: "Password updated successfully" });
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
      const authPatient = await requireAuthenticatedPatient(req, supabase);

      let body: Record<string, unknown>;
      try {
        body = await req.json();
      } catch {
        return errorResponse(400, "Bad Request", "Invalid JSON request body");
      }

      if (body.patientId != null && Number(body.patientId) !== authPatient.id) {
        return errorResponse(403, "Forbidden", "Cannot book an appointment on behalf of another patient");
      }

      const doctorId = Number(body.doctorId);
      const appointmentTime = typeof body.appointmentTime === "string" ? body.appointmentTime.trim() : "";
      const reason = typeof body.reason === "string" ? body.reason.trim() : null;

      const fieldErrors: Record<string, string> = {};
      if (!Number.isInteger(doctorId) || doctorId <= 0) fieldErrors.doctorId = "doctorId is required";
      if (!appointmentTime) fieldErrors.appointmentTime = "appointmentTime is required";
      if (reason && reason.length > 500) {
        fieldErrors.reason = "reason must be at most 500 characters";
      }
      if (Object.keys(fieldErrors).length > 0) {
        return errorResponse(400, "Bad Request", Object.values(fieldErrors).join("; "), fieldErrors);
      }

      const { data, error } = await supabase.rpc("book_appointment_atomic", {
        p_doctor_id: doctorId,
        p_patient_id: authPatient.id,
        p_patient_name: authPatient.name,
        p_patient_phone: authPatient.phone,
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
      const authPatient = await requireAuthenticatedPatient(req, supabase);

      const patientIdParam = url.searchParams.get("patientId");
      const phoneParam = url.searchParams.get("phone")?.trim();
      if (patientIdParam != null && Number(patientIdParam) !== authPatient.id) {
        return errorResponse(403, "Forbidden", "You can only view your own appointments");
      }
      if (phoneParam != null && phoneParam !== authPatient.phone) {
        return errorResponse(403, "Forbidden", "You can only view your own appointments");
      }

      const { data: rows, error } = await supabase
        .from("appointments")
        .select("id, appointment_time, status, reason, created_at, doctors(id, name, specialty, consultation_fee), patients(id, name, phone)")
        .eq("patient_id", authPatient.id)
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
      const authPatient = await requireAuthenticatedPatient(req, supabase);
      const appointmentId = Number(delMatch[1]);

      const { data: existing, error: fetchErr } = await supabase
        .from("appointments")
        .select("id, patient_id")
        .eq("id", appointmentId)
        .maybeSingle();
      if (fetchErr) throw fetchErr;
      if (!existing) {
        return errorResponse(404, "Not Found", `Appointment not found with id: ${appointmentId}`);
      }
      if (Number(existing.patient_id) !== authPatient.id) {
        return errorResponse(403, "Forbidden", "You can only cancel your own appointments");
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
    if (err instanceof HttpError) {
      return errorResponse(err.status, err.errorTitle, err.message, err.fieldErrors);
    }
    console.error("Unhandled edge function error:", err);
    return errorResponse(500, "Internal Server Error", "An unexpected error occurred");
  }
});
