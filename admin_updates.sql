-- ================================================================
--  ADMIN PORTAL & BOOKING VISIBILITY UPDATES
--  Run this script in: Supabase → SQL Editor → Run
-- ================================================================

-- ── 1. BOOKING VISIBILITY RULE ──────────────────────────────────
-- Drop the old policy where artists can see ALL bookings
DROP POLICY IF EXISTS "Bookings: artist views all" ON public.bookings;

-- Create the new policy: Artists only see 'pending' bookings OR bookings they accepted
CREATE POLICY "Bookings: artist views relevant"
    ON public.bookings FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.artists
            WHERE auth_id = auth.uid() AND is_active = true
        ) AND
        (status = 'pending' OR artist_id IN (SELECT id FROM public.artists WHERE auth_id = auth.uid()))
    );


-- ── 2. ADMIN RLS POLICIES ───────────────────────────────────────
-- Allow users with role = 'admin' to select all records

-- For profiles
DROP POLICY IF EXISTS "Profiles: admin can read all" ON public.profiles;
CREATE POLICY "Profiles: admin can read all"
    ON public.profiles FOR SELECT
    USING (
        EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
    );

-- For artists
DROP POLICY IF EXISTS "Artists: admin can read all" ON public.artists;
CREATE POLICY "Artists: admin can read all"
    ON public.artists FOR SELECT
    USING (
        EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
    );

-- For bookings
DROP POLICY IF EXISTS "Bookings: admin can read all" ON public.bookings;
CREATE POLICY "Bookings: admin can read all"
    ON public.bookings FOR SELECT
    USING (
        EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
    );


-- ── 3. SECURE ADD_ARTIST FUNCTION ───────────────────────────────
-- Only an admin can call this function

CREATE OR REPLACE FUNCTION public.add_artist(
    p_artist_code  TEXT,
    p_full_name    TEXT,
    p_password     TEXT,
    p_location     TEXT DEFAULT 'Bangalore',
    p_speciality   TEXT DEFAULT 'Makeup Artist',
    p_phone        TEXT DEFAULT NULL,
    p_bio          TEXT DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_email   TEXT;
    v_user_id UUID;
    v_is_admin BOOLEAN;
BEGIN
    -- Security Check: Is the caller an admin?
    SELECT (role = 'admin') INTO v_is_admin FROM public.profiles WHERE id = auth.uid();
    IF NOT COALESCE(v_is_admin, false) THEN
        RAISE EXCEPTION 'Unauthorized: Only admins can add artists.';
    END IF;

    -- Derive internal email: MS0001 → ms0001@melstastudio.internal
    v_email := lower(p_artist_code) || '@melstastudio.internal';

    -- Check if auth user already exists
    SELECT id INTO v_user_id
    FROM auth.users
    WHERE email = v_email;

    -- Create auth user if it doesn't exist yet
    IF v_user_id IS NULL THEN
        INSERT INTO auth.users (
            id,
            instance_id,
            email,
            encrypted_password,
            email_confirmed_at,
            role,
            aud,
            created_at,
            updated_at,
            raw_app_meta_data,
            raw_user_meta_data,
            is_super_admin,
            confirmation_token
        ) VALUES (
            gen_random_uuid(),
            '00000000-0000-0000-0000-000000000000',
            v_email,
            crypt(p_password, gen_salt('bf')),
            now(),
            'authenticated',
            'authenticated',
            now(),
            now(),
            '{"provider":"email","providers":["email"]}',
            '{}',
            false,
            ''
        )
        RETURNING id INTO v_user_id;
    END IF;

    -- Insert (or update) the artist row
    INSERT INTO public.artists (auth_id, artist_code, full_name, location, speciality, phone, bio)
    VALUES (v_user_id, upper(p_artist_code), p_full_name, p_location, p_speciality, p_phone, p_bio)
    ON CONFLICT (artist_code) DO UPDATE SET
        full_name  = EXCLUDED.full_name,
        location   = EXCLUDED.location,
        speciality = EXCLUDED.speciality,
        phone      = EXCLUDED.phone,
        bio        = EXCLUDED.bio,
        auth_id    = EXCLUDED.auth_id;

    RETURN '✅ Artist ' || upper(p_artist_code) || ' added successfully.';
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- ================================================================
-- HOW TO MAKE YOURSELF AN ADMIN:
-- Replace the email below with your Google login email, then run:
--
-- UPDATE public.profiles
-- SET role = 'admin'
-- WHERE email = 'your.email@gmail.com';
-- ================================================================
