const API = '/api';

let token = localStorage.getItem('token');

const authSection = document.getElementById('auth-section');
const notesSection = document.getElementById('notes-section');
const loginForm = document.getElementById('login-form');
const registerForm = document.getElementById('register-form');
const authMessage = document.getElementById('auth-message');
const notesMessage = document.getElementById('notes-message');
const notesList = document.getElementById('notes-list');

document.getElementById('tab-login').addEventListener('click', () => showTab('login'));
document.getElementById('tab-register').addEventListener('click', () => showTab('register'));
document.getElementById('logout-btn').addEventListener('click', logout);
loginForm.addEventListener('submit', handleLogin);
registerForm.addEventListener('submit', handleRegister);
document.getElementById('note-form').addEventListener('submit', handleCreateNote);

function showTab(tab) {
  document.getElementById('tab-login').classList.toggle('active', tab === 'login');
  document.getElementById('tab-register').classList.toggle('active', tab === 'register');
  loginForm.classList.toggle('hidden', tab !== 'login');
  registerForm.classList.toggle('hidden', tab !== 'register');
  authMessage.textContent = '';
}

function setMessage(el, text, type = '') {
  el.textContent = text;
  el.className = `message ${type}`.trim();
}

async function api(path, options = {}) {
  const headers = { 'Content-Type': 'application/json', ...(options.headers || {}) };
  if (token) headers.Authorization = `Bearer ${token}`;

  const response = await fetch(`${API}${path}`, { ...options, headers });
  const data = response.status !== 204 ? await response.json().catch(() => ({})) : null;

  if (!response.ok) {
    throw new Error(data?.detail || 'Request failed');
  }
  return data;
}

async function handleLogin(event) {
  event.preventDefault();
  setMessage(authMessage, '');
  try {
    const username = document.getElementById('login-username').value.trim();
    const password = document.getElementById('login-password').value;
    const data = await api('/login', {
      method: 'POST',
      body: JSON.stringify({ username, password }),
    });
    token = data.access_token;
    localStorage.setItem('token', token);
    showNotes();
  } catch (err) {
    setMessage(authMessage, err.message, 'error');
  }
}

async function handleRegister(event) {
  event.preventDefault();
  setMessage(authMessage, '');
  try {
    const username = document.getElementById('register-username').value.trim();
    const password = document.getElementById('register-password').value;
    await api('/register', {
      method: 'POST',
      body: JSON.stringify({ username, password }),
    });
    setMessage(authMessage, 'Account created. You can sign in now.', 'success');
    showTab('login');
  } catch (err) {
    setMessage(authMessage, err.message, 'error');
  }
}

function logout() {
  token = null;
  localStorage.removeItem('token');
  notesSection.classList.add('hidden');
  authSection.classList.remove('hidden');
  notesList.innerHTML = '';
}

async function showNotes() {
  authSection.classList.add('hidden');
  notesSection.classList.remove('hidden');
  await loadNotes();
}

async function loadNotes() {
  setMessage(notesMessage, '');
  try {
    const data = await api('/notes');
    notesList.innerHTML = '';
    if (!data.notes.length) {
      notesList.innerHTML = '<li class="note-item"><p>No notes yet. Create your first one above.</p></li>';
      return;
    }
    data.notes.forEach((note) => {
      const li = document.createElement('li');
      li.className = 'note-item';
      li.innerHTML = `
        <h3>${escapeHtml(note.title)}</h3>
        <p>${escapeHtml(note.content)}</p>
        <div class="note-meta">
          <span>${new Date(note.created_at).toLocaleString()}</span>
          <button class="delete-btn" data-id="${note.id}">Delete</button>
        </div>`;
      li.querySelector('.delete-btn').addEventListener('click', () => deleteNote(note.id));
      notesList.appendChild(li);
    });
  } catch (err) {
    if (err.message.includes('token') || err.message.includes('401')) {
      logout();
      return;
    }
    setMessage(notesMessage, err.message, 'error');
  }
}

async function handleCreateNote(event) {
  event.preventDefault();
  setMessage(notesMessage, '');
  try {
    const title = document.getElementById('note-title').value.trim();
    const content = document.getElementById('note-content').value;
    await api('/notes', {
      method: 'POST',
      body: JSON.stringify({ title, content }),
    });
    document.getElementById('note-form').reset();
    await loadNotes();
    setMessage(notesMessage, 'Note created.', 'success');
  } catch (err) {
    setMessage(notesMessage, err.message, 'error');
  }
}

async function deleteNote(id) {
  try {
    await api(`/notes/${id}`, { method: 'DELETE' });
    await loadNotes();
  } catch (err) {
    setMessage(notesMessage, err.message, 'error');
  }
}

function escapeHtml(text) {
  const div = document.createElement('div');
  div.textContent = text;
  return div.innerHTML;
}

if (token) {
  showNotes();
}
