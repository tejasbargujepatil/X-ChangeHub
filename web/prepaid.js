window.xchPay = async (key, order_id) => {
  if (!window.Razorpay) {
    await new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = 'https://checkout.razorpay.com/v1/checkout.js';
      script.onload = resolve;
      script.onerror = reject;
      document.head.appendChild(script);
    });
  }
  return new Promise(resolve => {
    new window.Razorpay({
      key, order_id, amount: 29900, currency: 'INR',
      name: 'XChangeHub', description: 'Premium for 30 days',
      handler: () => resolve(true),
      modal: { ondismiss: () => resolve(false) }
    }).open();
  });
};
