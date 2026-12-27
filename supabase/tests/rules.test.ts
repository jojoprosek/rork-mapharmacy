import { afterAll, beforeAll, expect, test } from "bun:test";
import { createTestDatabase } from "./rls-harness";

const db = await createTestDatabase({ auth: "supabase" });
const A = "00000000-0000-0000-0000-00000000000a";
const B = "00000000-0000-0000-0000-00000000000b";
const alice = { userId: A };
const order = (ph: string, med: string, extra = "", val = "") =>
  `insert into orders (pharmacy_id, medicine_id, payment, latitude, longitude, price, status, delivery_fee${extra}) values ('${ph}','${med}','cash',9.61,-13.645, 1, 'delivered', 0${val}) returning price, status, delivery_fee`;

beforeAll(async () => {
  await db.admin(`insert into auth.users (id) values ('${A}'), ('${B}')`);
  await db.admin(`insert into messages (user_id, pharmacy_id, text) values ('${B}','ex1','secret de B')`);
  await db.admin(`insert into orders (user_id, pharmacy_id, medicine_id, payment, latitude, longitude) values ('${B}','ex1','m01','cash',9.61,-13.645)`);
  await db.admin(`insert into storage.objects (bucket_id, name) values ('prescriptions','${B}/r.jpg')`);
});
afterAll(() => db.close());

test("le catalogue est public mais non modifiable", async () => {
  expect((await db.as("anon", (q) => q("select id from pharmacies"))).length).toBe(6);
  expect(await db.as(alice, (q) => q("update offers set price = 1 returning price"))).toEqual([]);
});
test("on ne lit que ses commandes, messages et ordonnances", async () => {
  for (const who of [alice, "anon" as const]) {
    expect(await db.as(who, (q) => q("select id from orders"))).toEqual([]);
    expect(await db.as(who, (q) => q("select id from messages"))).toEqual([]);
    expect(await db.as(who, (q) => q("select name from storage.objects"))).toEqual([]);
  }
});
test("le serveur fixe prix, frais et statut", async () => {
  const [row] = (await db.as(alice, (q) => q(order("ex1", "m01")))) as any[];
  expect(row.price).toBeGreaterThan(1);
  expect(row.status).toBe("pending");
  expect(row.delivery_fee).toBeGreaterThanOrEqual(4000);
});
test("commandes refusées : indisponible, sans livraison, sans ordonnance, trop loin", async () => {
  await expect(db.as(alice, (q) => q(order("ex1", "m03")))).rejects.toThrow(/disponible/);
  await expect(db.as(alice, (q) => q(order("ex5", "m01")))).rejects.toThrow(/livre pas/);
  await expect(db.as(alice, (q) => q(order("ex2", "m03")))).rejects.toThrow(/ordonnance/);
  await expect(db.as(alice, (q) => q(order("ex2", "m03", ", prescription_path", `, '${B}/r.jpg'`)))).rejects.toThrow(/non reconnue/);
  await expect(db.as(alice, (q) => q("insert into orders (pharmacy_id,medicine_id,payment,latitude,longitude) values ('ex1','m01','cash',35.6,139.7)"))).rejects.toThrow(/trop loin/);
});
test("on n'écrit ni à la place d'un autre ni de la pharmacie", async () => {
  await expect(db.as(alice, (q) => q(`insert into messages (user_id,pharmacy_id,text) values ('${B}','ex1','x')`))).rejects.toThrow(/row-level/);
  await expect(db.as(alice, (q) => q(`insert into messages (pharmacy_id,text,from_pharmacy) values ('ex1','x',true)`))).rejects.toThrow(/row-level/);
  await expect(db.as(alice, (q) => q(`insert into storage.objects (bucket_id,name) values ('prescriptions','${B}/x.jpg')`))).rejects.toThrow(/row-level/);
});
test("supprimer son compte n'efface que ses données", async () => {
  await db.as(alice, async (q) => {
    await q(`insert into messages (pharmacy_id,text) values ('ex1','à moi')`);
    await q("select delete_account()");
    await q("reset role");
    expect(await q("select text from messages")).toEqual([{ text: "secret de B" }]);
    expect((await q("select id from auth.users")).length).toBe(1);
  });
  await expect(db.as("anon", (q) => q("select delete_account()"))).rejects.toThrow(/permission/);
});
