/// Ограничения имени и тега. Дублируют серверные из `backend/user_rules.js`:
/// сервер остаётся источником правды, клиент нужен, чтобы человек не узнавал
/// про лимит уже после отправки формы.
const int kNicknameMaxLength = 40;
const int kTagMinLength = 3;
const int kTagMaxLength = 10;
