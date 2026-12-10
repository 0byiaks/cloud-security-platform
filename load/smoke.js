import http from 'k6/http';
import { sleep } from 'k6';

export const options = { vus: 5, duration: '2m' };

export default function () {
  http.get('http://localhost:9898/');
  http.get('http://localhost:9899/');
  http.get('http://localhost:9900/');
  sleep(0.5);
}
