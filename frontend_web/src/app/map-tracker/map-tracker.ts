import { Component, OnInit, OnDestroy, signal, ElementRef, ViewChild, AfterViewInit } from '@angular/core';
import { CommonModule } from '@angular/common';
import { ApiService, NGOLocation, FoodBatch } from '../services/api.service';
import { Subject, takeUntil, interval, switchMap, startWith, forkJoin } from 'rxjs';
import { environment } from '../../environments/environment';

@Component({
  selector: 'app-map-tracker',
  standalone: true,
  imports: [CommonModule],
  templateUrl: './map-tracker.html',
  styleUrl: './map-tracker.scss',
})
export class MapTrackerComponent implements OnInit, OnDestroy, AfterViewInit {
  @ViewChild('mapContainer', { static: false }) mapContainer!: ElementRef;

  private destroy$ = new Subject<void>();
  private map: any = null;
  private markers: Map<string, any> = new Map();
  private foodMarkers: Map<string, any> = new Map();
  private directionsRenderers: Map<string, any> = new Map();
  private directionsService: any;

  ngos = signal<NGOLocation[]>([]);
  foodBatches = signal<FoodBatch[]>([]);
  selectedNgo = signal<NGOLocation | null>(null);
  mapLoaded = signal(false);

  constructor(private api: ApiService) {}

  ngOnInit(): void {
    // Poll NGO locations and Food Batches every 10 seconds
    interval(10000)
      .pipe(
        startWith(0),
        switchMap(() => 
          forkJoin({
            ngos: this.api.getAllNGOs(),
            foods: this.api.getAvailableBatches()
          })
        ),
        takeUntil(this.destroy$)
      )
      .subscribe({
        next: (res) => {
          this.ngos.set(res.ngos);
          this.foodBatches.set(res.foods);
          this.updateNgoMarkers(res.ngos);
          this.updateFoodMarkers(res.foods, res.ngos);
        },
        error: () => {},
      });
  }

  ngAfterViewInit(): void {
    this.loadGoogleMaps();
  }

  ngOnDestroy(): void {
    this.destroy$.next();
    this.destroy$.complete();
  }

  private loadGoogleMaps(): void {
    // If already loaded, init immediately
    if ((window as any).google?.maps) {
      this.initMap();
      return;
    }

    // Remove any stale script tags to avoid duplicate-load warnings
    const existing = document.querySelector('script[data-gmaps]');
    if (existing) existing.remove();

    const script = document.createElement('script');
    script.setAttribute('data-gmaps', 'true');
    script.src = `https://maps.googleapis.com/maps/api/js?key=${environment.googleMapsApiKey}&callback=initFoodLoopMap&loading=async`;
    script.async = true;
    script.defer = true;

    (window as any).initFoodLoopMap = () => {
      this.initMap();
    };

    script.onerror = () => {
      console.warn('Google Maps failed to load.');
      this.mapLoaded.set(true); // show container anyway
    };

    document.head.appendChild(script);
  }

  private initMap(): void {
    if (!this.mapContainer?.nativeElement) return;

    const google = (window as any).google;
    this.map = new google.maps.Map(this.mapContainer.nativeElement, {
      center: { lat: 19.076, lng: 72.8777 }, // Mumbai
      zoom: 12,
      styles: this.getMapStyles(),
      disableDefaultUI: false,
      zoomControl: true,
      mapTypeControl: false,
      streetViewControl: false,
      fullscreenControl: true,
    });
    this.directionsService = new google.maps.DirectionsService();
    this.mapLoaded.set(true);
  }

  private updateNgoMarkers(ngos: NGOLocation[]): void {
    if (!this.map) return;

    const google = (window as any).google;
    if (!google?.maps) return;

    for (const ngo of ngos) {
      const pos = { lat: ngo.current_lat, lng: ngo.current_lng };

      if (this.markers.has(ngo.ngo_id)) {
        this.markers.get(ngo.ngo_id).setPosition(pos);
      } else {
        const marker = new google.maps.Marker({
          position: pos,
          map: this.map,
          title: `NGO Van: ${ngo.ngo_id}`,
          icon: {
            path: google.maps.SymbolPath.FORWARD_CLOSED_ARROW,
            scale: 6,
            fillColor: '#10b981',
            fillOpacity: 1,
            strokeColor: '#059669',
            strokeWeight: 2,
            rotation: 0,
          },
          animation: google.maps.Animation.DROP,
        });

        marker.addListener('click', () => {
          this.selectedNgo.set(ngo);
        });

        this.markers.set(ngo.ngo_id, marker);
      }
    }

    const activeIds = new Set(ngos.map((n) => n.ngo_id));
    for (const [id, marker] of this.markers) {
      if (!activeIds.has(id)) {
        marker.setMap(null);
        this.markers.delete(id);
      }
    }
  }

  private updateFoodMarkers(foods: FoodBatch[], ngos: NGOLocation[]): void {
    if (!this.map) return;

    const google = (window as any).google;
    if (!google?.maps) return;

    const activeFoodIds = new Set(foods.map((f) => f.id));

    // Cleanup stale food markers and routes
    for (const [id, marker] of this.foodMarkers) {
      if (!activeFoodIds.has(id)) {
        marker.setMap(null);
        this.foodMarkers.delete(id);
      }
    }
    for (const [id, renderer] of this.directionsRenderers) {
      if (!activeFoodIds.has(id)) {
        renderer.setMap(null);
        this.directionsRenderers.delete(id);
      }
    }

    for (const food of foods) {
      if (!food.pickup_lat || !food.pickup_lng) continue;

      const pos = { lat: food.pickup_lat, lng: food.pickup_lng };

      if (this.foodMarkers.has(food.id)) {
        this.foodMarkers.get(food.id).setPosition(pos);
      } else {
        const marker = new google.maps.Marker({
          position: pos,
          map: this.map,
          title: `${food.description || 'Food Batch'} · ${food.servings} servings · Click to route to nearest NGO`,
          icon: {
            url: 'http://maps.google.com/mapfiles/ms/icons/restaurant.png',
          },
          animation: google.maps.Animation.DROP,
        });

        // Click on food marker → find nearest NGO and draw route on map
        marker.addListener('click', () => {
          const nearest = this.findNearestNgo(food, ngos);
          if (nearest) {
            this.drawRouteOnMap(pos, { lat: nearest.current_lat, lng: nearest.current_lng }, food.id, '#22c55e');
          }
        });

        this.foodMarkers.set(food.id, marker);
      }

      // Auto-draw route if ngo_id already assigned by ML engine
      if (food.ngo_id) {
        const matchedNgo = ngos.find(n => n.ngo_id === food.ngo_id);
        if (matchedNgo && !this.directionsRenderers.has(food.id)) {
          const ngoPos = { lat: matchedNgo.current_lat, lng: matchedNgo.current_lng };
          this.drawRouteOnMap(pos, ngoPos, food.id, '#3b82f6');
        }
      } else {
        if (this.directionsRenderers.has(food.id)) {
          this.directionsRenderers.get(food.id).setMap(null);
          this.directionsRenderers.delete(food.id);
        }
      }
    }
  }

  private findNearestNgo(food: FoodBatch, ngos: NGOLocation[]): NGOLocation | null {
    if (!ngos.length || !food.pickup_lat || !food.pickup_lng) return null;
    let nearest = ngos[0];
    let minDist = this.haversine(food.pickup_lat, food.pickup_lng, nearest.current_lat, nearest.current_lng);
    for (let i = 1; i < ngos.length; i++) {
      const d = this.haversine(food.pickup_lat, food.pickup_lng, ngos[i].current_lat, ngos[i].current_lng);
      if (d < minDist) { minDist = d; nearest = ngos[i]; }
    }
    return nearest;
  }

  private haversine(lat1: number, lon1: number, lat2: number, lon2: number): number {
    const R = 6371;
    const dLat = (lat2 - lat1) * Math.PI / 180;
    const dLon = (lon2 - lon1) * Math.PI / 180;
    const a = Math.sin(dLat/2)**2 + Math.cos(lat1 * Math.PI / 180) * Math.cos(lat2 * Math.PI / 180) * Math.sin(dLon/2)**2;
    return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
  }

  private drawRouteOnMap(origin: {lat: number, lng: number}, dest: {lat: number, lng: number}, foodId: string, color: string): void {
    const google = (window as any).google;

    // Remove any existing renderer for this food
    if (this.directionsRenderers.has(foodId)) {
      this.directionsRenderers.get(foodId).setMap(null);
    }

    const renderer = new google.maps.DirectionsRenderer({
      map: this.map,
      suppressMarkers: true,
      polylineOptions: {
        strokeColor: color,
        strokeOpacity: 0.9,
        strokeWeight: 5,
      }
    });
    this.directionsRenderers.set(foodId, renderer);

    // Try Directions API first; fall back to straight geodesic polyline
    if (this.directionsService) {
      this.directionsService.route({
        origin,
        destination: dest,
        travelMode: google.maps.TravelMode.DRIVING,
      }, (response: any, status: string) => {
        if (status === 'OK') {
          renderer.setDirections(response);
        } else {
          // Fallback: draw a visible dashed straight line
          renderer.setMap(null);
          const polyline = new google.maps.Polyline({
            path: [origin, dest],
            geodesic: true,
            strokeColor: color,
            strokeOpacity: 0,
            strokeWeight: 0,
            icons: [{
              icon: { path: 'M 0,-1 0,1', strokeOpacity: 1, scale: 4 },
              offset: '0',
              repeat: '16px',
            }],
            map: this.map,
          });
          this.directionsRenderers.set(foodId, { setMap: (m: any) => polyline.setMap(m) });
        }
      });
    } else {
      // No directions service yet — straight line
      renderer.setMap(null);
      const polyline = new google.maps.Polyline({
        path: [origin, dest],
        geodesic: true,
        strokeColor: color,
        strokeOpacity: 0.8,
        strokeWeight: 4,
        map: this.map,
      });
      this.directionsRenderers.set(foodId, { setMap: (m: any) => polyline.setMap(m) });
    }
  }

  selectNgo(ngo: NGOLocation): void {
    this.selectedNgo.set(ngo);
    if (this.map) {
      this.map.panTo({ lat: ngo.current_lat, lng: ngo.current_lng });
      this.map.setZoom(15);
    }
  }

  getTimeSince(ping: string | null): string {
    if (!ping) return 'Never';
    const diff = Date.now() - new Date(ping).getTime();
    const secs = Math.floor(diff / 1000);
    if (secs < 60) return `${secs}s ago`;
    const mins = Math.floor(secs / 60);
    return `${mins}m ago`;
  }

  private getMapStyles(): any[] {
    return [
      { elementType: 'geometry', stylers: [{ color: '#1d2c4d' }] },
      { elementType: 'labels.text.fill', stylers: [{ color: '#8ec3b9' }] },
      { elementType: 'labels.text.stroke', stylers: [{ color: '#1a3646' }] },
      { featureType: 'road', elementType: 'geometry', stylers: [{ color: '#304a7d' }] },
      { featureType: 'road', elementType: 'geometry.stroke', stylers: [{ color: '#255763' }] },
      { featureType: 'water', elementType: 'geometry', stylers: [{ color: '#0e1626' }] },
      { featureType: 'poi', elementType: 'geometry', stylers: [{ color: '#283d6a' }] },
    ];
  }
}
