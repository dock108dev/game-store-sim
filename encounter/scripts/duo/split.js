// One synthetic queue, two real launches. Only the first launch seeds data.
(() => {
    const key = 'replay-junction.shop-floor.v1';
    const marker = 'rj-refunded';
    const {check, keys, until, arrive} = window.checkout;
    const saved = () => JSON.parse(localStorage.getItem(key));
    const choose = index => keys(...Array(index).fill('Tab'), 'Enter');
    const refunded = () => {
        const d = saved();
        check(d.day === 3 && d.cash === 7500 && d.service.balances.Sam === 960 &&
              d.service.refunds === 1400 && d.service.credit_restored === 960 &&
              !d.service.sales['3'] && d.items['3'].location === 'quarantine' &&
              d.items['3'].product === 'orbit' && d.items['3'].seller === 'Sam',
              'refund did not restore the original tender and copy');
    };

    async function play() {
        if (localStorage.getItem(marker)) {
            refunded();
            await keys('e');
            await until(() => saved().carried === '1', 'next pickup');
            refunded();
            return report('PASS refunded shop reopened and picked up #1');
        }
        await arrive();
        const before = saved();
        const id = before.queue[0];
        check(before.day === 2 && before.cash === 7500 && before.service.balances.Sam === 960 &&
              before.customers[id].name === 'Sam' && before.items['3'].location === 'customer',
              'expected Sam waiting with Orbit');
        await keys('e');
        await until(() => saved().customers[id].scanned === 1, 'split scan');
        check(!saved().receipts.length && saved().cash === 7500, 'scan charged');
        await keys('e');
        await until(() => saved().sold === 1, 'split payment');
        const paid = saved();
        const line = paid.service.sales['3'];
        check(paid.cash === 7940 && paid.service.balances.Sam === 0 && !paid.items['3'] &&
              paid.receipts.length === 1 && paid.receipts[0].total === 1400 &&
              line.receipt === id && line.credit === 960 && line.cash_paid === 440,
              'wrong split payment');
        report('SPLIT sold #3 cash=7940 paid=440 credit=960');
        await until(() => {
            const d = saved();
            return !d.seller.t && Object.values(d.customers).every(c => ['gone','cancelled'].includes(c.state));
        }, 'waiting for closing time');
        await keys('e');
        await until(() => saved().phase === 'report', 'count till');
        await choose(2); // Back, Start day 3
        await until(() => saved().day === 3, 'advance');
        await keys('Escape');
        await choose(9); // Back and eight Desk links through Service desk
        await choose(3); // Back, Exchange, Refund
        check(saved().cash === 7940 && !saved().service.refunds, 'refund without confirmation');
        await choose(2); // Back, Confirm refund
        await until(() => saved().service.refunds === 1400, 'confirm refund');
        refunded();
        localStorage.setItem(marker, '1');
        report('PASS split refunded #3 cash=7500 restored=960');
    }
    const fail = error => report('FAIL split ' + error.message);
    try {
        if (!localStorage.getItem(marker)) {
            check(localStorage.length === 0, 'expected fresh split profile');
            localStorage.setItem(key, __QUEUE__);
        }
        window.shopReady = () => play().catch(fail);
    } catch (error) { fail(error); }
})();
