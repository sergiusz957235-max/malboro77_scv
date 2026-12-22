const hud = document.getElementById('hud');
const vehiclePanel = document.getElementById('vehicle');
const currency = new Intl.NumberFormat('pl-PL', {
    maximumFractionDigits: 0,
});

function setMeter(name, value) {
    const percentage = Math.max(0, Math.min(100, Number(value) || 0));
    document.getElementById(`${name}-bar`).style.width = `${percentage}%`;
    document.getElementById(`${name}-value`).textContent = `${percentage}%`;
}

window.addEventListener('message', ({ data }) => {
    if (data.action !== 'update') return;

    hud.classList.toggle('visible', Boolean(data.visible));
    vehiclePanel.classList.toggle('visible', Boolean(data.inVehicle));

    setMeter('health', data.health);
    setMeter('armor', data.armor);
    setMeter('hunger', data.hunger);
    setMeter('thirst', data.thirst);

    document.getElementById('cash').textContent = `$${currency.format(Number(data.cash) || 0)}`;
    document.getElementById('bank').textContent = `$${currency.format(Number(data.bank) || 0)}`;
    document.getElementById('speed-value').textContent = Math.max(0, Number(data.speed) || 0);
    document.getElementById('fuel-value').textContent = `${Math.max(0, Math.min(100, Number(data.fuel) || 0))}%`;
    document.getElementById('fuel-bar').style.width = `${Math.max(0, Math.min(100, Number(data.fuel) || 0))}%`;
});

fetch(`https://${GetParentResourceName()}/ready`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: '{}',
});
