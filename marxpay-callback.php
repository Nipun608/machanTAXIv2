<?php
/**
 * Marx IPG Payment Callback Result Page for MachanTAXI
 * 
 * This standalone script receives the callback from Marx IPG,
 * confirms the payment with the Marx API, and displays a result 
 * page to the user.
 */

// ==========================================
// CONFIGURATION
// ==========================================
// Replace with your actual Live Merchant API Key from Marx IPG
$marx_api_key = 'N2I2NDU0MjQtYzg5YS00MzEwLTk2OTQtYmMyMzkwY2VhYjU2XzU3NzE='; 

// Set to true if you are testing with the Sandbox environment
$is_sandbox = false; 

// ==========================================

$api_base_url = $is_sandbox 
    ? 'https://payment.api.dev.marxpos.com/api/v4/ipg/orders' 
    : 'https://payment.v4.api.marx.lk/api/v4/ipg/orders';

// Function to make API calls to Marx IPG
function make_marx_api_call($method, $endpoint, $payload, $api_key) {
    $ch = curl_init();
    
    curl_setopt($ch, CURLOPT_URL, $endpoint);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_HTTPHEADER, [
        'Content-Type: application/json',
        'Accept: application/json',
        'merchant-api-key: ' . $api_key
    ]);
    
    if ($method === 'PUT') {
        curl_setopt($ch, CURLOPT_CUSTOMREQUEST, 'PUT');
        curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($payload));
    }
    
    $response = curl_exec($ch);
    $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
    
    if (curl_errno($ch)) {
        return ['error' => curl_error($ch)];
    }
    
    curl_close($ch);
    
    $responseData = json_decode($response, true);
    
    if ($httpCode !== 200 && $httpCode !== 201) {
        return ['error' => $responseData['message'] ?? 'Unknown API error (HTTP ' . $httpCode . ')'];
    }
    
    return $responseData;
}

$payment_status = 'pending';
$error_message = '';
$trId = $_GET['trId'] ?? $_GET['tr_id'] ?? null;
$merchantRID = $_GET['merchantRID'] ?? $_GET['merchant_rid'] ?? null;

// The user might have cancelled or failed before getting trId
if (isset($_GET['status']) && (strtoupper($_GET['status']) === 'CANCELLED' || strtoupper($_GET['status']) === 'DECLINED')) {
    $payment_status = 'failed';
    $error_message = 'Payment was cancelled or declined by the user.';
} else if ($trId && $merchantRID) {
    // We have the transaction IDs, we must make the PUT request to confirm/capture it.
    $endpoint = $api_base_url . '/' . urlencode($trId);
    $payload = ['merchantRID' => $merchantRID];
    
    $response = make_marx_api_call('PUT', $endpoint, $payload, $marx_api_key);
    
    if (isset($response['error'])) {
        $payment_status = 'failed';
        $error_message = 'Failed to confirm payment with Marx IPG: ' . $response['error'];
    } else if (isset($response['status']) && $response['status'] === 0) {
        $payment_status = 'success';
    } else {
        $payment_status = 'failed';
        $error_message = $response['message'] ?? 'Unknown confirmation error.';
    }
} else {
    $payment_status = 'failed';
    $error_message = 'Invalid payment callback parameters. Missing transaction details.';
}

?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
    <title>Payment Result - MachanTAXI</title>
    <style>
        body {
            font-family: 'Segoe UI', Roboto, Helvetica, Arial, sans-serif;
            margin: 0;
            padding: 0;
            background-color: #f5f7fa;
            display: flex;
            justify-content: center;
            align-items: center;
            min-height: 100vh;
            color: #333;
        }
        .container {
            background-color: white;
            border-radius: 12px;
            box-shadow: 0 8px 24px rgba(0,0,0,0.1);
            padding: 40px 30px;
            text-align: center;
            max-width: 400px;
            width: 90%;
        }
        .icon {
            width: 80px;
            height: 80px;
            border-radius: 50%;
            display: flex;
            justify-content: center;
            align-items: center;
            margin: 0 auto 24px;
        }
        .success-icon {
            background-color: #e8fcfa; /* MachanTAXI theme color light */
            color: #00d2c0; /* MachanTAXI theme color primary */
        }
        .error-icon {
            background-color: #fee2e2;
            color: #ef4444;
        }
        svg {
            width: 40px;
            height: 40px;
        }
        h1 {
            font-size: 24px;
            margin: 0 0 12px;
            color: #1a1a1a;
        }
        p {
            font-size: 16px;
            line-height: 1.5;
            color: #666;
            margin: 0 0 24px;
        }
        .error-details {
            font-size: 14px;
            color: #ef4444;
            background-color: #fef2f2;
            padding: 12px;
            border-radius: 8px;
            margin-bottom: 24px;
            word-break: break-all;
        }
        .btn {
            display: inline-block;
            background-color: #00d2c0; /* MachanTAXI theme primary */
            color: white;
            text-decoration: none;
            font-weight: 600;
            padding: 14px 24px;
            border-radius: 8px;
            width: 100%;
            box-sizing: border-box;
            transition: background-color 0.2s;
        }
        .btn:hover {
            background-color: #00b8a8;
        }
        .brand {
            margin-top: 32px;
            font-size: 14px;
            color: #999;
            font-weight: 500;
        }
    </style>
</head>
<body>
    <div class="container">
        <?php if ($payment_status === 'success'): ?>
            <div class="icon success-icon">
                <svg fill="none" stroke="currentColor" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5" d="M5 13l4 4L19 7"></path></svg>
            </div>
            <h1>Payment Successful!</h1>
            <p>Thank you. Your payment has been successfully processed and confirmed.</p>
            <p style="font-size: 14px; color: #888;">Transaction ID: <?php echo htmlspecialchars($trId); ?></p>
        <?php else: ?>
            <div class="icon error-icon">
                <svg fill="none" stroke="currentColor" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5" d="M6 18L18 6M6 6l12 12"></path></svg>
            </div>
            <h1>Payment Failed</h1>
            <p>We couldn't confirm your payment. Your account has not been charged.</p>
            <?php if (!empty($error_message)): ?>
                <div class="error-details">
                    <?php echo htmlspecialchars($error_message); ?>
                </div>
            <?php endif; ?>
        <?php endif; ?>
        
        <div class="brand">MachanTAXI</div>
    </div>
</body>
</html>
