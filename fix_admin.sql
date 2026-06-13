-- ================================================================
-- FIX: Remove recursive policies and open admin access
-- Run this in Supabase SQL Editor
-- ================================================================

-- 1. Drop the recursive policies that caused the error
DROP POLICY IF EXISTS "Profiles: admin can read all" ON public.profiles;
DROP POLICY IF EXISTS "Artists: admin can read all" ON public.artists;
DROP POLICY IF EXISTS "Bookings: admin can read all" ON public.bookings;

-- 2. Create open read policies for the no-login admin portal
-- (Note: this makes data readable without login, as requested)
CREATE POLICY "Profiles: public read" ON public.profiles FOR SELECT USING (true);
CREATE POLICY "Artists: public read" ON public.artists FOR SELECT USING (true);
CREATE POLICY "Bookings: public read" ON public.bookings FOR SELECT USING (true);

-- 3. Update the add_artist function to remove the login check
-- so the admin portal can call it without needing a password/session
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
BEGIN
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
