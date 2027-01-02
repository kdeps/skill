# salon-booking

Customers ask for an appointment on a web page. The salon sees the list of a day.
No AI model is used, so there is nothing large to download.

Start it (in this folder): `kdeps run`. Stop it: Ctrl+C.

- Customers: http://localhost:16395/
- Salon only: http://localhost:16395/owner.html (asks once for the token: `kdeps config --token`)

The appointments are in `data/salon.db`. Copy that file to back them up.

To change the times on offer, edit `enum:` in `resources/book.yaml`, then run
`kdeps add page /api/v1/book` and start the agent again.
Check your changes with `kdeps validate .` and `kdeps test`.
