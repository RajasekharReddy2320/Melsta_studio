-- ================================================================
--  MELSTA STUDIO — ADD ARTIST FUNCTION
--  Run this in: Supabase → SQL Editor → Run
--
--  This creates a helper function add_artist() that:
--    1. Creates the Supabase auth account automatically
--    2. Inserts the artist into the artists table
--    3. No UUID copying, no dashboard steps needed
--
--  EMAIL IS INTERNAL — artist never sees it:
--    MS0001 → ms0001@melstastudio.internal
-- ================================================================


-- ── STEP 1: Create the helper function ───────────────────────────
-- Run this ONCE. After that you can add artists with a single SELECT call.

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
            now(),                                         -- auto-confirmed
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

    RETURN '✅ Artist ' || upper(p_artist_code) || ' added. Login: ' || upper(p_artist_code) || ' / ' || p_password;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- ================================================================
--  STEP 2: Add Artist MS0001 (Bangalore)
--  artist_code, full_name, password, location, speciality
-- ================================================================

SELECT public.add_artist(
    'MS0001',
    'Makeup Artist 1',
    '12345678',
    'Bangalore',
    'Bridal & Editorial Makeup'
);


-- ================================================================
--  TO ADD MORE ARTISTS — just copy the block above and change the values
-- ================================================================

-- SELECT public.add_artist('MS0002', 'Priya Sharma',  'password123', 'Bangalore', 'Hair & Makeup');
-- SELECT public.add_artist('MS0003', 'Ananya Reddy',  'password456', 'Bangalore', 'Editorial & Film');
-- SELECT public.add_artist('MS0004', 'Divya Menon',   'password789', 'Bangalore', 'Bridal Specialist');

-- ================================================================
--  OTHER USEFUL COMMANDS
-- ================================================================

-- View all artists:
-- SELECT artist_code, full_name, location, speciality, is_active, created_at FROM public.artists;

-- Deactivate an artist (blocks dashboard access):
-- UPDATE public.artists SET is_active = false WHERE artist_code = 'MS0002';

-- Re-activate an artist:
-- UPDATE public.artists SET is_active = true WHERE artist_code = 'MS0002';

-- Change artist password (run in SQL Editor):
-- UPDATE auth.users
-- SET encrypted_password = crypt('newpassword', gen_salt('bf'))
-- WHERE email = 'ms0002@melstastudio.internal';

-- ================================================================
