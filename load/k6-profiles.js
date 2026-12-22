import http from 'k6/http';
import { check } from 'k6';

const profile = __ENV.K6_PROFILE || 'rampa';

const profiles = {
  rampa: {
    executor: 'ramping-arrival-rate',
    startRate: 2,
    timeUnit: '1s',
    preAllocatedVUs: 20,
    maxVUs: 50,
    stages: [
      { target: 15, duration: '1m' },
      { target: 15, duration: '1m' },
      { target: 0, duration: '30s' },
    ],
  },
  pico: {
    executor: 'ramping-arrival-rate',
    startRate: 2,
    timeUnit: '1s',
    preAllocatedVUs: 30,
    maxVUs: 80,
    stages: [
      { target: 5, duration: '30s' },
      { target: 40, duration: '30s' },
      { target: 5, duration: '1m' },
    ],
  },
  sostenida: {
    executor: 'constant-arrival-rate',
    rate: 8,
    timeUnit: '1s',
    duration: '3m',
    preAllocatedVUs: 15,
    maxVUs: 30,
  },
};

export const options = {
  scenarios: { [profile]: profiles[profile] },
  thresholds: {
    http_req_duration: ['p(95)<400'],
    http_req_failed: ['rate<0.001'],
  },
};

function pedidoAleatorio() {
  const n = Math.floor(Math.random() * 10000);
  return { cliente: `Farmacia-${n}`, monto_centavos: 10000 + (n % 50000) };
}

export default function () {
  const r = http.post(` ${__ENV.API}/api/pedidos `, JSON.stringify(pedidoAleatorio()), {
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${__ENV.TOKEN}`,
    },
  });
  check(r, { creado: (x) => x.status === 201 });
}
