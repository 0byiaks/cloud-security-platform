import http from 'k6/http';
import { sleep } from 'k6';

export const options = { vus: 5, duration: '2m' };

export default function () {
  http.get('http://frontend-podinfo.app.svc:9898/');
  http.get('http://orders-podinfo.app.svc:9898/');
  http.get('http://payments-podinfo.app.svc:9898/');
  sleep(0.5);
}
