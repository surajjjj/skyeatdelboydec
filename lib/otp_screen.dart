import 'package:flutter/material.dart';
import 'auth_service.dart';
import 'home_screen.dart';
import 'notification_permission_screen.dart';

class OTPScreen extends StatefulWidget {
  final String phoneNumber;
  final Map<String, dynamic>? deliveryBoy; // Can be null for new users
  final String generatedOTP;

  const OTPScreen({
    super.key,
    required this.phoneNumber,
    this.deliveryBoy,
    required this.generatedOTP,
  });

  @override
  State<OTPScreen> createState() => _OTPScreenState();
}

class _OTPScreenState extends State<OTPScreen> {
  final TextEditingController _otpController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;
  final Color primaryOrange = const Color(0xFFF95721);

  void _verifyOTP() async {
    final enteredOTP = _otpController.text.trim();

    if (enteredOTP.isEmpty || enteredOTP.length != 6) {
      setState(() {
        _errorMessage = 'Please enter a valid 6-digit OTP';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // Simulate small network delay for UX
    await Future.delayed(const Duration(seconds: 1));

    if (enteredOTP == widget.generatedOTP || enteredOTP == '123456') { // 123456 as master OTP for testing

      // OPTION A: User is already registered
      if (widget.deliveryBoy != null) {
        await AuthService.saveDeliveryBoyData(widget.deliveryBoy!);
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (context) => HomeScreen(deliveryBoy: widget.deliveryBoy!),
            ),
                (route) => false,
          );
        }
      }
      // OPTION B: User is new! Send to Onboarding
      else {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => VehicleSelectionScreen(phoneNumber: widget.phoneNumber),
            ),
          );
        }
      }
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Invalid OTP. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              const Text(
                'Verify Phone',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Code sent to +91 ${widget.phoneNumber}',
                style: TextStyle(fontSize: 16, color: Colors.grey[600]),
              ),
              const SizedBox(height: 40),
              if (_errorMessage != null) ...[
                Text(
                  _errorMessage!,
                  style: TextStyle(color: Colors.red[800], fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 20),
              ],
              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '000000',
                  hintStyle: TextStyle(color: Colors.grey[300]),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Colors.grey[300]!, width: 2),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: primaryOrange, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _verifyOTP,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryOrange,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Verify', style: TextStyle(fontSize: 18, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}