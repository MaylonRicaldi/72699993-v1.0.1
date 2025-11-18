import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'carrito_global.dart';
import 'auth_screen.dart';

class CarritoScreen extends StatefulWidget {
  final List<Map<String, dynamic>> initialCart;
  const CarritoScreen({Key? key, required this.initialCart}) : super(key: key);

  @override
  State<CarritoScreen> createState() => _CarritoScreenState();
}

class _CarritoScreenState extends State<CarritoScreen> {
  late List<Map<String, dynamic>> _cart;
  bool _processing = false;
  String? _metodoPagoSeleccionado; // <-- Método de pago seleccionado

  @override
  void initState() {
    super.initState();
    _cart = List.from(widget.initialCart);
  }

  void _actualizarCantidad(int index, int nuevaCantidad) {
    setState(() {
      if (nuevaCantidad <= 0) {
        _cart.removeAt(index);
      } else {
        _cart[index]['cantidad'] = nuevaCantidad;
        _cart[index]['total'] = nuevaCantidad * (_cart[index]['precio'] ?? 0.0);
      }
      carritoGlobal = List.from(_cart);
    });
  }

  double _calcularTotal() => _cart.fold(0.0, (sum, item) => sum + (item['total'] ?? 0.0));
  double _calcularIgv() => _calcularTotal() * 0.18;
  double _calcularSubtotal() => _calcularTotal() - _calcularIgv();

  void _vaciarCarrito() {
    setState(() {
      _cart.clear();
      carritoGlobal.clear();
    });
  }

  Future<void> _confirmarPago() async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) return;

    setState(() => _processing = true);

    try {
      final uid = usuario.uid;
      final pedidoData = {
        'fecha': FieldValue.serverTimestamp(),
        'subtotal': _calcularSubtotal(),
        'igv': _calcularIgv(),
        'total': _calcularTotal(),
        'estado': 'Pendiente',
        'productos': _cart,
      };

      await FirebaseFirestore.instance
          .collection('Usuarios')
          .doc(uid)
          .collection('Pedidos')
          .add(pedidoData);

      final carrito = await FirebaseFirestore.instance
          .collection('Usuarios')
          .doc(uid)
          .collection('Carrito')
          .get();

      for (var doc in carrito.docs) await doc.reference.delete();

      carritoGlobal.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Pedido confirmado 🎉")),
      );

      Navigator.pop(context); // Regresa al catálogo
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
      _metodoPagoSeleccionado = null; // Limpiamos después del pedido
    }
  }

  void _procesoPago() async {
    final usuario = FirebaseAuth.instance.currentUser;

    if (usuario == null) {
      // No logueado: ir a AuthScreen
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AuthScreen(
            fromCart: true,
            total: _calcularTotal(),
            productos: _cart,
          ),
        ),
      );

      if (result == true) {
        // Después del login exitoso, mostramos método solo si no está seleccionado
        if (_metodoPagoSeleccionado == null) _mostrarMetodoPago();
      }
      return;
    }

    // Ya logueado: mostramos método solo si no está seleccionado
    if (_metodoPagoSeleccionado == null) _mostrarMetodoPago();
  }

  void _mostrarMetodoPago() {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 10,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Seleccionar Método de Pago',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal.shade700),
                ),
                const SizedBox(height: 15),
                _metodoPagoItem('Tarjeta de Crédito', Icons.credit_card),
                _metodoPagoItem('Transferencia Bancaria', Icons.account_balance),
                _metodoPagoItem('PayPal', Icons.account_balance_wallet),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _metodoPagoItem(String nombre, IconData icono) {
    return InkWell(
      onTap: () {
        Navigator.pop(context);
        _mostrarConfirmacionPago(nombre);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.teal.shade50,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(color: Colors.black12, blurRadius: 4, offset: const Offset(0, 2)),
          ],
        ),
        child: Row(
          children: [
            Icon(icono, color: Colors.teal.shade700),
            const SizedBox(width: 12),
            Text(nombre, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  void _mostrarConfirmacionPago(String metodoPago) {
    _metodoPagoSeleccionado = metodoPago; // Guardamos método seleccionado
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 10,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Confirmar Compra',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal.shade700),
                ),
                const SizedBox(height: 15),
                Text(
                  '¿Deseas confirmar la compra con el método de pago: $metodoPago?',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey.shade300,
                          foregroundColor: Colors.black87,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Cancelar', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _confirmarPago();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal.shade400,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text(
                          'Confirmar',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color turquesa = Colors.teal.shade400;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: turquesa,
        elevation: 6,
        centerTitle: true,
        title: const Text(
          "Resumen de Pedido",
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (_cart.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_forever, color: Colors.white),
              onPressed: _vaciarCarrito,
            ),
        ],
      ),
      body: _cart.isEmpty
          ? const Center(
              child: Text(
                "Tu carrito está vacío",
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: _cart.length,
                    itemBuilder: (context, i) {
                      final item = _cart[i];
                      final nombre = item['nombre'] ?? 'Producto';
                      final imagen = item['imagen'] ?? '';
                      final precio = item['precio'] ?? 0.0;
                      final cantidad = item['cantidad'] ?? 1;
                      final total = item['total'] ?? precio;

                      return Card(
                        elevation: 4,
                        shadowColor: Colors.black26,
                        margin: const EdgeInsets.only(bottom: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: imagen.isNotEmpty
                                    ? Image.network(imagen, width: 85, height: 85, fit: BoxFit.cover)
                                    : Container(
                                        width: 85,
                                        height: 85,
                                        color: Colors.grey[200],
                                        child: const Icon(Icons.image, size: 40),
                                      ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(nombre, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                                    const SizedBox(height: 4),
                                    Text('S/. ${precio.toStringAsFixed(2)} c/u',
                                        style: const TextStyle(color: Colors.grey, fontSize: 14)),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        _circleBtn(icon: Icons.remove, color: Colors.redAccent, onTap: () => _actualizarCantidad(i, cantidad - 1)),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          child: Text('$cantidad', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                        ),
                                        _circleBtn(icon: Icons.add, color: Colors.green, onTap: () => _actualizarCantidad(i, cantidad + 1)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Text('S/. ${total.toStringAsFixed(2)}',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: turquesa)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, -3)),
                    ],
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _rowTotal("Subtotal", _calcularSubtotal()),
                      const SizedBox(height: 6),
                      _rowTotal("IGV (18%)", _calcularIgv()),
                      const Divider(height: 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("TOTAL", style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
                          Text("S/. ${_calcularTotal().toStringAsFixed(2)}",
                              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: turquesa)),
                        ],
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _cart.isEmpty || _processing ? null : _procesoPago,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: turquesa,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 4,
                          ),
                          child: _processing
                              ? const CircularProgressIndicator(color: Colors.white)
                              : const Text("Confirmar Pedido",
                                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _rowTotal(String label, double value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
        Text("S/. ${value.toStringAsFixed(2)}",
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.black87)),
      ],
    );
  }

  Widget _circleBtn({required IconData icon, required Color color, required VoidCallback onTap}) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(50),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
