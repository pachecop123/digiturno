<template>
  <AppNavbar v-if="!hideNavbar" />
  <router-view />
</template>

<script setup>
import { computed } from 'vue'
import { useRoute } from 'vue-router'
import AppNavbar from './components/AppNavbar.vue'

const route = useRoute()

// Kiosco y pantalla pública van a TV: sin barra de navegación
const hideNavbar = computed(() => route.path === '/kiosk' || route.path === '/display')
</script>
