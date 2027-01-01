import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Método no permitido." }), {
      status: 405, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceKey) throw new Error("Faltan secretos de Supabase en la función.");

    const authHeader = req.headers.get("Authorization") || "";
    const token = authHeader.replace(/^Bearer\s+/i, "");
    if (!token) throw new Error("No autorizado.");

    const authClient = createClient(url, anonKey, { auth: { persistSession: false }, global: { headers: { Authorization: "Bearer " + token } } });
    const { data: authData, error: authError } = await authClient.auth.getUser(token);
    if (authError || !authData.user || authData.user.app_metadata?.role !== "admin") {
      throw new Error("Solo un administrador puede crear accesos de repartidor.");
    }

    const service = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const body = await req.json();
    const applicationId = body.application_id;
    if (!applicationId) throw new Error("Falta el ID de la solicitud.");

    const { data: application, error: appError } = await service
      .from("worker_applications")
      .select("id,email,full_name,phone,status")
      .eq("id", applicationId)
      .single();
    if (appError || !application) throw new Error("No se encontró la solicitud: " + (appError?.message || ""));
    if (application.status !== "approved") throw new Error("Primero debes aprobar la solicitud.");
    if (!application.email) throw new Error("La solicitud no tiene correo electrónico.");

    const email = application.email.trim().toLowerCase();
    const { data: users, error: usersError } = await service.auth.admin.listUsers({ page: 1, perPage: 1000 });
    if (usersError) throw usersError;
    const existing = users.users.find(u => (u.email || "").toLowerCase() === email);
    if (existing) {
      if (existing.app_metadata?.role === "admin") {
        throw new Error("Ese correo pertenece a una cuenta de administrador. El repartidor debe usar otro correo.");
      }
      if (existing.app_metadata?.role === "driver") {
        throw new Error("Ese correo ya tiene una cuenta de repartidor. Puede iniciar sesión en el panel.");
      }
      throw new Error("Ese correo ya está registrado en MandadosHN. Para no modificar una cuenta existente, solicita otro correo para el repartidor.");
    }

    const redirectTo = "https://mandadoshn.vercel.app/activar-repartidor.html";
    const { data: invited, error: inviteError } = await service.auth.admin.inviteUserByEmail(email, {
      redirectTo,
      data: { full_name: application.full_name, phone: application.phone, account_type: "driver" },
    });
    if (inviteError) throw inviteError;
    if (!invited.user) throw new Error("Supabase no devolvió el usuario invitado.");

    const { error: roleError } = await service.auth.admin.updateUserById(invited.user.id, {
      app_metadata: { ...invited.user.app_metadata, role: "driver" },
    });
    if (roleError) throw roleError;

    return new Response(JSON.stringify({
      success: true,
      invite_sent: true,
      email,
      message: "Invitación enviada al correo del repartidor.",
    }), { headers: { ...corsHeaders, "Content-Type": "application/json" } });
  } catch (error) {
    return new Response(JSON.stringify({ success: false, error: error?.message || "Error inesperado." }), {
      status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
