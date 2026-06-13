const { createClient } = require('@supabase/supabase-js');

const supabaseUrl = 'https://snikjjgcmhppqqtlgxgx.supabase.co';
const supabaseKey = 'sb_publishable_UqEzizFZn-S05pRfhzQvjg_gqx_UeTs';
const supabase = createClient(supabaseUrl, supabaseKey);

async function test() {
    console.log("Checking if artists table is accessible...");
    const { data, error } = await supabase.from('artists').select('*').limit(1);
    
    if (error) {
        console.error("Error fetching artists:", error);
    } else {
        console.log("Success! Artists row:", data);
        if (data && data.length > 0 && 'local_password' in data[0]) {
            console.log("SUCCESS: local_password column exists!");
        } else if (data && data.length > 0) {
            console.log("FAIL: local_password column DOES NOT EXIST.");
        }
    }
}

test();
