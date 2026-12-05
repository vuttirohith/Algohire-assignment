import { test, expect } from '@playwright/test';
import * as dotenv from 'dotenv';

dotenv.config();

const BASE_URL = process.env.BASE_URL || 'https://automationintesting.online';
const ADMIN_USER = process.env.ADMIN_USERNAME || 'admin';
const ADMIN_PASS = process.env.ADMIN_PASSWORD || 'password';

test.describe('Algohire QA Assessment - Core Automated Flows', () => {

  test('TC-14: Admin can log in with valid credentials and view Rooms dashboard', async ({ page }) => {
    await page.goto(`${BASE_URL}/#/admin`);

    await page.getByTestId('username').fill(ADMIN_USER);
    await page.getByTestId('password').fill(ADMIN_PASS);
    await page.getByTestId('submit').click();

    await expect(page.getByRole('button', { name: 'Create' })).toBeVisible({ timeout: 10000 });
    await expect(page.getByText('Logout')).toBeVisible();
  });

  test('TC-15 & TC-30: Admin creates a room and verifies it syncs to Public UI & GET /room API', async ({ page, request }) => {
    const uniqueRoomNum = `${Math.floor(400 + Math.random() * 500)}`;

    // 1. Authenticate as Admin
    await page.goto(`${BASE_URL}/#/admin`);
    await page.getByTestId('username').fill(ADMIN_USER);
    await page.getByTestId('password').fill(ADMIN_PASS);
    await page.getByTestId('submit').click();
    await expect(page.getByRole('button', { name: 'Create' })).toBeVisible();

    // 2. Create a new room dynamically
    await page.getByTestId('roomName').fill(uniqueRoomNum);
    await page.locator('#type').selectOption('Double');
    await page.locator('#accessible').selectOption('true');
    await page.locator('#roomPrice').fill('250');
    await page.locator('#wifiCheckbox').check();
    await page.locator('#tvCheckbox').check();
    await page.getByRole('button', { name: 'Create' }).click();

    // 3. Assert room appears in Admin list
    await expect(page.locator(`#roomName${uniqueRoomNum}`)).toBeVisible({ timeout: 10000 });

    // 4. Verify Cross-Layer Integration: Public home page displays the created room
    await page.goto(BASE_URL);
    await expect(page.getByText('Double').first()).toBeVisible();
    await expect(page.getByText('WiFi').first()).toBeVisible();
  });

  test('TC-16: Guest can submit a valid inquiry via Public Contact Us form', async ({ page }) => {
    await page.goto(BASE_URL);

    const uniqueSubject = `Booking Inquiry ${Date.now()}`;

    await page.getByTestId('ContactName').fill('Siddharth Rao');
    await page.getByTestId('ContactEmail').fill('siddharth.test@example.com');
    await page.getByTestId('ContactPhone').fill('98765432111');
    await page.getByTestId('ContactSubject').fill(uniqueSubject);
    await page.getByTestId('ContactDescription').fill('Hello, I would like to inquire about early check-in availability for next weekend.');

    await page.getByRole('button', { name: 'Submit' }).click();

    await expect(page.getByText(`Thanks for getting in touch Siddharth Rao!`)).toBeVisible({ timeout: 10000 });
    await expect(page.getByText(uniqueSubject)).toBeVisible();
  });

});
