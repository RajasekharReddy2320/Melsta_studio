-- ================================================================
-- FIX: Update add_artist to also create auth.identities
-- Supabase requires an identity row for the user to be able to log in.
-- Run this in Supabase SQL Editor
-- ================================================================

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
        -- 1. Insert into auth.users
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

    -- 2. Ensure auth.identities exists (REQUIRED for Supabase login to work)
    -- Using INSERT ... ON CONFLICT to fix artists that were created previously without it
    INSERT INTO auth.identities (
        id,
        user_id,
        identity_data,
        provider,
        provider_id,
        last_sign_in_at,
        created_at,
        updated_at
    ) VALUES (
        gen_random_uuid(),
        v_user_id,
        format('{"sub":"%s","email":"%s"}', v_user_id::text, v_email)::jsonb,
        'email',
        v_user_id::text,
        now(),
        now(),
        now()
    ) ON CONFLICT (provider_id, provider) DO NOTHING;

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

    -- Update the password if the user already existed
    IF v_user_id IS NOT NULL THEN
        UPDATE auth.users 
        SET encrypted_password = crypt(p_password, gen_salt('bf'))
        WHERE id = v_user_id;
    END IF;

    RETURN '✅ Artist ' || upper(p_artist_code) || ' added successfully.';
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
