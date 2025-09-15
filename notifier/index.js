const express = require('express');
const bodyParser = require('body-parser');
const app = express();
app.use(bodyParser.json());

app.post('/notify', (req, res) => {
  const rand = Math.random();
  console.log('Notifier received:', req.body);
  if (rand < 0.5) {
    console.log('Notifier: Simulating failure (500)');
    return res.status(500).json({ ok: false, msg: 'temporary error' });
  }
  console.log('Notifier: success');
  res.json({ ok: true });
});

const port = 4000;
app.listen(port, () => console.log('notifier listening on', port));
