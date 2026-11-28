module codex_login

import codex_login.token_data

// login/src/lib.rs reexports the owned credential payload from its public module.
pub type TokenData = token_data.TokenData
