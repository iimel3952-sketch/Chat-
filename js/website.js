
const menu=document.querySelector('.menu');const links=document.querySelector('.links');
if(menu&&links){menu.addEventListener('click',()=>links.classList.toggle('open'));}
const form=document.querySelector('#chat-form');const box=document.querySelector('#messages');const input=document.querySelector('#message');
function add(text,me){const d=document.createElement('div');d.className='bubble'+(me?' me':'');d.textContent=text;box.appendChild(d);box.scrollTop=box.scrollHeight;}
if(form){const saved=JSON.parse(localStorage.getItem('chat-preview')||'[]');saved.forEach(m=>add(m,true));
form.addEventListener('submit',e=>{e.preventDefault();const text=input.value.trim();if(!text)return;add(text,true);saved.push(text);localStorage.setItem('chat-preview',JSON.stringify(saved.slice(-50)));input.value='';setTimeout(()=>add('Preview only: live delivery is not connected yet.',false),350);});}
