-- Team-member roles: per-stage incharge (assigns jobbers + approves their work).
alter type app_role add value if not exists 'stitch_incharge';
alter type app_role add value if not exists 'trim_incharge';
alter type app_role add value if not exists 'pack_incharge';
