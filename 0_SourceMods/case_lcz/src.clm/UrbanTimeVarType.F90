module UrbanTimeVarType

  !------------------------------------------------------------------------------
  ! !DESCRIPTION:
  ! Minimal urban time-varying data support for the current CLM baseline.
  ! This compatibility version avoids the older cdeps stream interface and
  ! provides a fixed fallback maximum building temperature for urban landunits.
  !
  ! !USES:
  use shr_kind_mod    , only : r8 => shr_kind_r8
  use decompMod       , only : bounds_type
  use histFileMod     , only : hist_addfld1d
  use clm_varcon      , only : spval
  use LandunitType    , only : lun
  use clm_varctl      , only : iulog
  !
  implicit none
  private

  real(r8), parameter, private :: t_building_max_default = 308.15_r8

  type, public :: urbantv_type
     real(r8), public, pointer :: t_building_max(:)
   contains
     procedure, public :: Init
     procedure, public :: urbantv_init
     procedure, public :: urbantv_interp
  end type urbantv_type

contains

  subroutine Init(this, bounds, NLFilename)
    class(urbantv_type)           :: this
    type(bounds_type), intent(in) :: bounds
    character(len=*), intent(in)  :: NLFilename

    integer :: begl, endl

    begl = bounds%begl
    endl = bounds%endl

    allocate(this%t_building_max(begl:endl))

    call this%urbantv_init(bounds, NLFilename)
    call this%urbantv_interp(bounds)

    call hist_addfld1d(fname='TBUILD_MAX', units='K', &
         avgflag='A', long_name='prescribed maximum interior building temperature', &
         ptr_lunit=this%t_building_max, default='inactive', set_nourb=spval, &
         l2g_scale_type='unity')

  end subroutine Init

  subroutine urbantv_init(this, bounds, NLFilename)
    class(urbantv_type)           :: this
    type(bounds_type), intent(in) :: bounds
    character(len=*), intent(in)  :: NLFilename

    call this%urbantv_interp(bounds)

    write(iulog,*) ' '
    write(iulog,*) 'UrbanTimeVarType: using fixed fallback TBUILD_MAX for urban landunits.'
    write(iulog,*) 'UrbanTimeVarType: NLFilename ignored in this compatibility build: ', trim(NLFilename)
    write(iulog,*) 'UrbanTimeVarType: fallback TBUILD_MAX (K) = ', t_building_max_default
    write(iulog,*) ' '

  end subroutine urbantv_init

  subroutine urbantv_interp(this, bounds)
    class(urbantv_type)           :: this
    type(bounds_type), intent(in) :: bounds

    integer :: l

    do l = bounds%begl, bounds%endl
       if (lun%urbpoi(l)) then
          this%t_building_max(l) = t_building_max_default
       else
          this%t_building_max(l) = spval
       end if
    end do

  end subroutine urbantv_interp

end module UrbanTimeVarType
